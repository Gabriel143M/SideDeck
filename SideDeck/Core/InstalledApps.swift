import Foundation
import Combine

/// An app SideDeck put on the Home Screen, remembered so the next build can be
/// offered the way a store offers updates.
///
/// iOS gives an app no way to read another app's version, so this is a record of
/// what SideDeck installed — not a scan of the phone.
struct InstalledApp: Codable, Identifiable, Hashable {
    var bundleID: String
    var name: String
    var version: String?
    var ipaURL: String?
    var installedAt: Date

    var id: String { bundleID.lowercased() }
}

/// The install history behind the App Store tab's Updates section.
@MainActor
final class InstalledApps: ObservableObject {

    @Published private(set) var apps: [InstalledApp] = []

    private let fileURL: URL

    init() {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory,
                                                in: .userDomainMask,
                                                appropriateFor: nil,
                                                create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        fileURL = base.appendingPathComponent("sidedeck-installed.json")
        load()
    }

    /// Called once iOS has been handed a build. The record keeps the version
    /// that was installed, which is what a newer listing is compared against.
    /// SideDeck's own update is not an installed app, so it never lands here.
    func record(bundleID: String, name: String, version: String?, ipaURL: String?) {
        let key = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, key.caseInsensitiveCompare(Bundle.main.bundleIdentifier ?? "") != .orderedSame else {
            return
        }

        let entry = InstalledApp(bundleID: key,
                                 name: name,
                                 version: version,
                                 ipaURL: ipaURL,
                                 installedAt: Date())

        if let index = apps.firstIndex(where: { $0.id == entry.id }) {
            // A reinstall keeps the name the newest listing gives it.
            apps[index] = entry
        } else {
            apps.append(entry)
            apps.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        save()
    }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let stored = try? JSONDecoder().decode([InstalledApp].self, from: data) else { return }
        apps = stored
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(apps) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
