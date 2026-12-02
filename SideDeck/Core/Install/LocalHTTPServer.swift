import Foundation
import Network

/// A tiny HTTP/1.1 server that lives inside the app.
///
/// iOS's `itms-services` installer fetches a manifest and then the IPA itself
/// over HTTPS; those requests land here. It also serves the app icons the
/// manifest points at, and a plain-HTTP copy of the trust profile so Safari can
/// download it before the phone trusts our CA.
final class LocalHTTPServer {

    struct Resource {
        enum Body {
            case data(Data)
            case file(URL)
        }

        var contentType: String
        var body: Body
        var allowsRange: Bool

        init(contentType: String, body: Body, allowsRange: Bool = false) {
            self.contentType = contentType
            self.body = body
            self.allowsRange = allowsRange
        }
    }

    enum StartFailure: LocalizedError {
        case tlsUnavailable
        case listener(String)

        var errorDescription: String? {
            switch self {
            case .tlsUnavailable:
                return "The local install certificate couldn't be loaded."
            case .listener(let message):
                return "The local install server couldn't start: \(message)"
            }
        }
    }

    private let tls: Bool
    private let queue = DispatchQueue(label: "com.sidedeck.localinstall.server")
    private var listener: NWListener?
    private var routes: [String: Resource] = [:]
    private var startContinuation: CheckedContinuation<UInt16, Error>?
    private(set) var port: UInt16 = 0

    init(tls: Bool) {
        self.tls = tls
    }

    var baseURL: URL? {
        guard port > 0 else { return nil }
        let host = tls ? LocalTLSIdentity.host : "127.0.0.1"
        return URL(string: "\(tls ? "https" : "http")://\(host):\(port)")
    }

    var isRunning: Bool { port > 0 }

    // MARK: Lifecycle

    func start() async throws -> UInt16 {
        let parameters: NWParameters
        if tls {
            do {
                parameters = try Self.tlsParameters()
            } catch {
                throw StartFailure.tlsUnavailable
            }
        } else {
            parameters = .tcp
        }
        parameters.allowLocalEndpointReuse = true

        let listener: NWListener
        do {
            listener = try NWListener(using: parameters, on: .any)
        } catch {
            throw StartFailure.listener(error.localizedDescription)
        }
        self.listener = listener
        listener.newConnectionHandler = { [weak self] connection in
            self?.accept(connection)
        }

        return try await withCheckedThrowingContinuation { continuation in
            startContinuation = continuation
            listener.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    self.port = listener.port?.rawValue ?? 0
                    self.finishStart(.success(self.port))
                case .failed(let error):
                    self.finishStart(.failure(StartFailure.listener(error.localizedDescription)))
                case .cancelled:
                    self.finishStart(.failure(StartFailure.listener("cancelled")))
                default:
                    break
                }
            }
            listener.start(queue: self.queue)
        }
    }

    func route(_ path: String, _ resource: Resource) {
        queue.sync { routes[path] = resource }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.listener?.cancel()
            self.listener = nil
            self.routes.removeAll()
            self.port = 0
        }
    }

    private func finishStart(_ result: Result<UInt16, Error>) {
        guard let continuation = startContinuation else { return }
        startContinuation = nil
        continuation.resume(with: result)
    }

    private static func tlsParameters() throws -> NWParameters {
        let options = NWProtocolTLS.Options()
        let identity = try LocalTLSIdentity.makeServerIdentity()
        sec_protocol_options_set_local_identity(options.securityProtocolOptions, identity)
        sec_protocol_options_set_min_tls_protocol_version(options.securityProtocolOptions, .TLSv12)
        return NWParameters(tls: options, tcp: NWProtocolTCP.Options())
    }

    // MARK: Connections

    private func accept(_ connection: NWConnection) {
        connection.stateUpdateHandler = { state in
            if case .failed = state { connection.cancel() }
        }
        connection.start(queue: queue)
        receive(connection, buffer: Data())
    }

    private func receive(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, complete, error in
            guard let self else {
                connection.cancel()
                return
            }
            var buffer = buffer
            if let data { buffer.append(data) }

            if let end = buffer.range(of: Data("\r\n\r\n".utf8)) {
                let head = String(decoding: buffer[..<end.lowerBound], as: UTF8.self)
                self.respond(to: connection, request: head)
                return
            }
            if complete || error != nil || buffer.count > 16_384 {
                connection.cancel()
                return
            }
            self.receive(connection, buffer: buffer)
        }
    }

    private func respond(to connection: NWConnection, request: String) {
        let lines = request.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else {
            connection.cancel()
            return
        }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else {
            connection.cancel()
            return
        }

        let method = String(parts[0]).uppercased()
        var path = String(parts[1])
        if let query = path.firstIndex(of: "?") { path = String(path[..<query]) }
        if path.isEmpty { path = "/" }

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
            let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            headers[name] = value
        }

        guard let resource = routes[path] else {
            sendText("Not Found", status: 404, to: connection)
            return
        }

        switch resource.body {
        case .data(let data):
            sendData(data, resource: resource, headOnly: method == "HEAD", to: connection)
        case .file(let url):
            streamFile(url, resource: resource, range: headers["range"], headOnly: method == "HEAD", to: connection)
        }
    }

    // MARK: Responses

    private func sendText(_ text: String, status: Int, to connection: NWConnection) {
        var header = "HTTP/1.1 \(status) \(status == 404 ? "Not Found" : "OK")\r\n"
        header += "Content-Type: text/plain; charset=utf-8\r\n"
        header += "Content-Length: \(text.utf8.count)\r\n"
        header += "Connection: close\r\n\r\n"
        var payload = Data(header.utf8)
        payload.append(Data(text.utf8))
        connection.send(content: payload,
                        contentContext: .defaultMessage,
                        isComplete: true,
                        completion: .contentProcessed { _ in connection.cancel() })
    }

    private func sendData(_ data: Data, resource: Resource, headOnly: Bool, to connection: NWConnection) {
        var header = "HTTP/1.1 200 OK\r\n"
        header += "Content-Type: \(resource.contentType)\r\n"
        header += "Content-Length: \(data.count)\r\n"
        header += "Accept-Ranges: bytes\r\n"
        header += "Cache-Control: no-store\r\n"
        header += "Connection: close\r\n\r\n"

        var payload = Data(header.utf8)
        if !headOnly { payload.append(data) }
        connection.send(content: payload,
                        contentContext: .defaultMessage,
                        isComplete: true,
                        completion: .contentProcessed { _ in connection.cancel() })
    }

    private func streamFile(_ url: URL,
                            resource: Resource,
                            range: String?,
                            headOnly: Bool,
                            to connection: NWConnection) {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = (attributes[.size] as? NSNumber)?.intValue, size > 0 else {
            sendText("Not Found", status: 404, to: connection)
            return
        }

        // iOS resumes large downloads with a Range header, so honour it.
        var start = 0
        var end = size - 1
        var partial = false
        if resource.allowsRange, let range, range.hasPrefix("bytes=") {
            let spec = range.dropFirst("bytes=".count).split(separator: "-", omittingEmptySubsequences: false)
            if spec.count == 2 {
                if let value = Int(spec[0]) {
                    start = value
                    partial = true
                }
                if let value = Int(spec[1]), value >= start {
                    end = min(value, size - 1)
                } else {
                    end = size - 1
                }
            }
        }

        if start >= size || start < 0 {
            var header = "HTTP/1.1 416 Range Not Satisfiable\r\n"
            header += "Content-Range: bytes */\(size)\r\n"
            header += "Content-Length: 0\r\n"
            header += "Connection: close\r\n\r\n"
            connection.send(content: Data(header.utf8),
                            contentContext: .defaultMessage,
                            isComplete: true,
                            completion: .contentProcessed { _ in connection.cancel() })
            return
        }

        let length = end - start + 1
        var header = "HTTP/1.1 \(partial ? "206 Partial Content" : "200 OK")\r\n"
        header += "Content-Type: \(resource.contentType)\r\n"
        header += "Content-Length: \(length)\r\n"
        header += "Accept-Ranges: bytes\r\n"
        if partial { header += "Content-Range: bytes \(start)-\(end)/\(size)\r\n" }
        header += "Cache-Control: no-store\r\n"
        header += "Connection: close\r\n\r\n"

        guard let handle = try? FileHandle(forReadingFrom: url) else {
            connection.cancel()
            return
        }
        try? handle.seek(toOffset: UInt64(start))

        if headOnly {
            try? handle.close()
            connection.send(content: Data(header.utf8),
                            contentContext: .defaultMessage,
                            isComplete: true,
                            completion: .contentProcessed { _ in connection.cancel() })
            return
        }

        connection.send(content: Data(header.utf8),
                        contentContext: .defaultMessage,
                        isComplete: false,
                        completion: .contentProcessed { [weak self] error in
            if error != nil {
                try? handle.close()
                connection.cancel()
                return
            }
            self?.stream(handle: handle, remaining: length, connection: connection)
        })
    }

    private func stream(handle: FileHandle, remaining: Int, connection: NWConnection) {
        guard remaining > 0 else {
            try? handle.close()
            connection.send(content: nil,
                            contentContext: .defaultMessage,
                            isComplete: true,
                            completion: .contentProcessed { _ in connection.cancel() })
            return
        }

        let chunk = (try? handle.read(upToCount: min(256 * 1024, remaining))) ?? Data()
        guard !chunk.isEmpty else {
            try? handle.close()
            connection.cancel()
            return
        }

        connection.send(content: chunk,
                        contentContext: .defaultMessage,
                        isComplete: false,
                        completion: .contentProcessed { [weak self] error in
            if error != nil {
                try? handle.close()
                connection.cancel()
                return
            }
            self?.stream(handle: handle, remaining: remaining - chunk.count, connection: connection)
        })
    }
}
