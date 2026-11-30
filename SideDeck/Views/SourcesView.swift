import SwiftUI

struct SourcesView: View {
    @EnvironmentObject private var store: StoreModel
    @State private var showingAdd = false
    @State private var note: String?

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
                    Text("SideDeck only displays what a source publishes. It never signs or installs apps itself.")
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

    private func row(_ record: SourceRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.cached?.name ?? "Loading…")
                        .font(.headline)
                    Text(record.url)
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
