import SwiftUI

struct SourcesView: View {
    @EnvironmentObject private var store: StoreModel
    @State private var showingAdd = false
    @State private var note: String?
    @State private var isBulkAdding = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.sources) { record in
                        row(record)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    store.removeSource(record.id)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }

                    if store.sources.isEmpty {
                        Text("No sources yet. Add one below.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Added sources")
                } footer: {
                    Text("Any AltStore or SideStore source link works. A free Apple ID can only sign 3 sideloaded apps at once, so pick what you actually use.")
                }

                Section {
                    ForEach(RecommendedSource.all) { source in
                        Button {
                            Task { await add(source) }
                        } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(source.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(source.note)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 8)
                                if isAdded(source) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Theme.accent)
                                } else {
                                    Text("\(source.appCount)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .disabled(isAdded(source))
                    }

                    Button {
                        Task { await addAll() }
                    } label: {
                        Label(isBulkAdding ? "Adding…" : "Add all recommendations",
                              systemImage: "square.stack.3d.up")
                    }
                    .disabled(isBulkAdding)
                } header: {
                    Text("Recommended sources")
                } footer: {
                    Text("\(RecommendedSource.totalListings) listings between them, reachable on \(RecommendedSource.verifiedOn). These host open-source and first-party builds only — catalogs that re-upload paid App Store apps are not listed, because those are the ones that get revoked.")
                }

                Section("Actions") {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("Add source by URL", systemImage: "plus")
                    }

                    Button {
                        Task { await store.refreshAll() }
                    } label: {
                        Label(store.isRefreshing ? "Refreshing…" : "Refresh all sources", systemImage: "arrow.clockwise")
                    }
                    .disabled(store.isRefreshing)

                    Button {
                        note = Installer.performAddSource(StoreModel.defaultSourceURL, target: store.installTarget)
                    } label: {
                        Label("Add SideStore's source in SideStore", systemImage: "shippingbox")
                    }
                }

                Section {
                    Link(destination: URL(string: "https://docs.sidestore.io")!) {
                        Label("SideStore documentation", systemImage: "book")
                    }
                    Link(destination: URL(string: "https://sidestore.io")!) {
                        Label("sidestore.io", systemImage: "safari")
                    }
                } header: {
                    Text("Learn more")
                } footer: {
                    Text("SideDeck only displays what a source publishes. With a certificate imported it signs and installs those builds itself; otherwise it hands them to the engine you picked.")
                }
            }
            .navigationTitle("Sources")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddSourceSheet()
            }
            .alert("SideDeck", isPresented: Binding(
                get: { note != nil },
                set: { if !$0 { note = nil } }
            )) {
                Button("OK", role: .cancel) { note = nil }
            } message: {
                Text(note ?? "")
            }
        }
    }

    private func isAdded(_ source: RecommendedSource) -> Bool {
        store.sources.contains { normalised($0.url) == normalised(source.url) }
    }

    private func normalised(_ raw: String) -> String {
        var text = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "https://" + text }
        while text.hasSuffix("/") { text.removeLast() }
        return text
    }

    private func add(_ source: RecommendedSource) async {
        guard !isAdded(source) else { return }
        Haptics.tap()
        let added = await store.addSource(source.url)
        note = added
            ? "\(source.name) added — its apps are in Browse."
            : (store.lastError ?? "Couldn't load \(source.name).")
        store.lastError = nil
    }

    private func addAll() async {
        guard !isBulkAdding else { return }
        isBulkAdding = true
        defer { isBulkAdding = false }

        var added = 0
        for source in RecommendedSource.all where !isAdded(source) {
            if await store.addSource(source.url) { added += 1 }
        }
        store.lastError = nil
        note = added == 0
            ? "Every recommended source is already in your list."
            : "Added \(added) sources — pull down in Browse to see them."
    }

    private func row(_ record: SourceRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.cached?.name ?? "Loading…")
                        .font(.headline)
                    Text(StoreModel.displayURL(record.url))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                if store.isRefreshing, record.cached == nil {
                    ProgressView()
                }
            }

            HStack(spacing: 12) {
                Label("\(record.cached?.appList.count ?? 0) apps", systemImage: "square.grid.2x2")
                if let updated = record.updatedAt {
                    Label(updated.formatted(date: .abbreviated, time: .shortened), systemImage: "clock")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)

            if let error = record.lastError {
                Text(error)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Add source

struct AddSourceSheet: View {
    @EnvironmentObject private var store: StoreModel
    @Environment(\.dismiss) private var dismiss

    @State private var urlText = ""
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://example.com/source.json", text: $urlText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                } header: {
                    Text("Source URL")
                } footer: {
                    Text("Paste the link to any AltStore or SideStore source. SideDeck downloads it and lists its apps in Browse.")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Add Source")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Task { await add() }
                    }
                    .disabled(urlText.trimmingCharacters(in: .whitespaces).isEmpty || isWorking)
                }
            }
            .overlay {
                if isWorking {
                    ProgressView()
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
    }

    private func add() async {
        isWorking = true
        defer { isWorking = false }

        let added = await store.addSource(urlText)
        if added {
            Haptics.success()
            dismiss()
        } else {
            errorMessage = store.lastError
            store.lastError = nil
        }
    }
}
