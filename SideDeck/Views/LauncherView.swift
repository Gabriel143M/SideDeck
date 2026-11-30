import SwiftUI
import UIKit

struct LauncherView: View {
    @EnvironmentObject private var store: StoreModel
    @State private var editing: LauncherEntry?
    @State private var isAdding = false
    @State private var alertMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 74), spacing: 22)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Tap to open. Long-press a tile to edit or remove it.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.top, 12)

                    if store.entries.isEmpty {
                        Text("No shortcuts yet — tap + to add one, or restore the built-in set in Settings.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 20)
                    }

                    LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
                        ForEach(store.entries) { entry in
                            Button {
                                open(entry)
                            } label: {
                                LauncherTile(entry: entry)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    editing = entry
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                Button(role: .destructive) {
                                    store.deleteEntry(entry.id)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 28)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Launcher")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        isAdding = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $editing) { entry in
                LauncherEditor(entry: entry)
            }
            .sheet(isPresented: $isAdding) {
                LauncherEditor(entry: nil)
            }
            .alert("SideDeck", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("OK", role: .cancel) { alertMessage = nil }
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private func open(_ entry: LauncherEntry) {
        Haptics.tap()

        if let url = webURL(entry.schemeURL), Installer.open(url) {
            return
        }
        if let fallback = entry.fallbackURL, let url = webURL(fallback), Installer.open(url) {
            return
        }
        alertMessage = "\(entry.name) isn't installed and there's no fallback link for it. Long-press the tile to add an App Store fallback."
    }
}

// MARK: - Editor

struct LauncherEditor: View {
    let entry: LauncherEntry?

    @EnvironmentObject private var store: StoreModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft: LauncherEntry
    @State private var errorMessage: String?

    init(entry: LauncherEntry?) {
        self.entry = entry
        _draft = State(initialValue: entry ?? LauncherEntry(
            name: "",
            subtitle: "",
            symbol: "app.fill",
            colorHex: "#7C5CFF",
            schemeURL: ""
        ))
    }

    private var isNew: Bool { entry == nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        LauncherTile(entry: draft)
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }

                Section("Shortcut") {
                    TextField("Name", text: $draft.name)
                    TextField("Subtitle", text: Binding(
                        get: { draft.subtitle ?? "" },
                        set: { draft.subtitle = $0 }
                    ))
                    TextField("URL scheme, e.g. instagram://app", text: $draft.schemeURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    TextField("App Store search link", text: Binding(
                        get: { draft.fallbackURL ?? "" },
                        set: { draft.fallbackURL = $0 }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    Button("Use App Store search for this name") {
                        draft.fallbackURL = LauncherEntry.appStoreSearch(draft.name.isEmpty ? "App" : draft.name)
                    }
                    .disabled(draft.name.isEmpty)
                } header: {
                    Text("Fallback")
                } footer: {
                    Text("Opened when the app isn't installed. Leave empty to do nothing.")
                }

                Section("Icon") {
                    TextField("SF Symbol name", text: $draft.symbol)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 38), spacing: 10)], spacing: 10) {
                        ForEach(LauncherEntry.palette, id: \.self) { hex in
                            Button {
                                draft.colorHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle().strokeBorder(Color.primary, lineWidth: draft.colorHex == hex ? 2 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button(isNew ? "Add shortcut" : "Save changes") {
                        save()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty
                              || draft.schemeURL.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .navigationTitle(isNew ? "New Shortcut" : "Edit Shortcut")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func save() {
        var completed = draft
        completed.name = completed.name.trimmingCharacters(in: .whitespaces)
        completed.schemeURL = completed.schemeURL.trimmingCharacters(in: .whitespaces)
        if completed.subtitle?.isEmpty == true { completed.subtitle = nil }
        if completed.fallbackURL?.isEmpty == true { completed.fallbackURL = nil }

        guard !completed.name.isEmpty, !completed.schemeURL.isEmpty else {
            errorMessage = "A name and a URL scheme are required."
            return
        }
        guard webURL(completed.schemeURL) != nil else {
            errorMessage = "That URL scheme can't be opened."
            return
        }

        if isNew {
            store.addEntry(completed)
        } else {
            store.updateEntry(completed)
        }
        Haptics.success()
        dismiss()
    }
}
