import SwiftUI

struct FolderView: View {
    let owner: String
    let name: String
    let branch: String
    let path: String
    @Environment(AppModel.self) private var model

    @State private var entries: [GHContent] = []
    @State private var loaded = false
    @State private var errorText: String?

    private var title: String {
        path.isEmpty ? name : (path as NSString).lastPathComponent
    }

    var body: some View {
        Group {
            if !loaded && entries.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.large)
                    Text("در حال خواندن پوشه…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorText, entries.isEmpty {
                ContentUnavailableView {
                    Label("پوشه باز نشد", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorText)
                } actions: {
                    Button("تلاش دوباره") {
                        Task { await load() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else if entries.isEmpty {
                ContentUnavailableView("پوشه خالی است", systemImage: "folder")
            } else {
                List(entries) { entry in
                    if entry.isDirectory {
                        NavigationLink(value: Route.folder(owner: owner, name: name, branch: branch, path: entry.path)) {
                            EntryRow(entry: entry)
                        }
                    } else {
                        NavigationLink(value: Route.file(owner: owner, name: name, branch: branch, path: entry.path)) {
                            EntryRow(entry: entry)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .refreshable {
                    await load()
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await load()
        }
    }

    private func load() async {
        errorText = nil
        do {
            let list = try await model.client.contents(owner: owner, name: name, path: path, ref: branch)
            entries = list.sorted { a, b in
                if a.isDirectory != b.isDirectory { return a.isDirectory }
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
        } catch {
            errorText = error.localizedDescription
        }
        loaded = true
    }
}
