import SwiftUI

struct RepoView: View {
    let owner: String
    let name: String
    @Environment(AppModel.self) private var model

    enum Tab: String, CaseIterable, Identifiable {
        case files
        case releases

        var id: String { rawValue }
        var title: String {
            switch self {
            case .files:
                return "فایل‌ها"
            case .releases:
                return "انتشارها"
            }
        }
    }

    @State private var repo: GHRepo?
    @State private var loadingRepo = false
    @State private var errorText: String?

    @State private var tab: Tab = .files
    @State private var branches: [GHBranch] = []
    @State private var branch = ""
    @State private var entries: [GHContent] = []
    @State private var loadingEntries = false
    @State private var entriesError: String?
    @State private var loadedEntries = false

    @State private var downloadingZip = false
    @State private var zipError: String?
    @State private var savedZip: SavedFile?

    var body: some View {
        Group {
            if let repo {
                loaded(repo)
            } else if loadingRepo || errorText == nil {
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.large)
                    Text("در حال باز کردن مخزن…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView {
                    Label("مخزن باز نشد", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorText ?? "مشکلی پیش اومد")
                } actions: {
                    Button("تلاش دوباره") {
                        Task { await loadRepo(force: true) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("\(owner)/\(name)")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadRepo(force: false)
        }
        .alert("دانلود ZIP نشد", isPresented: Binding(
            get: { zipError != nil },
            set: { if !$0 { zipError = nil } }
        )) {
            Button("باشه", role: .cancel) {}
        } message: {
            Text(zipError ?? "")
        }
        .sheet(item: $savedZip) { file in
            SavedFileSheet(file: file)
        }
    }

    @ViewBuilder
    private func loaded(_ repo: GHRepo) -> some View {
        VStack(spacing: 0) {
            header(repo)
            Picker("بخش", selection: $tab) {
                ForEach(Tab.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            if tab == .files {
                filesContent
            } else {
                ReleasesPanel(owner: owner, name: name)
            }
        }
        .toolbar {
            if tab == .files {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    branchMenu
                    zipButton
                }
            }
        }
    }

    private func header(_ repo: GHRepo) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: repo.isPrivate ? "lock.fill" : "book.closed.fill")
                    .foregroundStyle(repo.isPrivate ? Color.orange : Color.accentColor)
                Text(repo.name)
                    .font(.title3.bold())
                    .lineLimit(1)
                if repo.isPrivate {
                    Text("خصوصی")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.16), in: Capsule())
                }
                Spacer(minLength: 0)
            }
            if let description = repo.description, !description.isEmpty {
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 12) {
                Label(repo.owner.login, systemImage: "person")
                Label("\(repo.stargazersCount)", systemImage: "star")
                if let language = repo.language {
                    Label(language, systemImage: "chevron.left.forwardslash.chevron.right")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var branchMenu: some View {
        Menu {
            if branches.isEmpty {
                Text("شاخه‌ای نیست")
            } else {
                ForEach(branches) { item in
                    Button {
                        switchBranch(to: item.name)
                    } label: {
                        if item.name == branch {
                            Label(item.name, systemImage: "checkmark")
                        } else {
                            Text(item.name)
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "arrow.triangle.branch")
                Text(branch.isEmpty ? "شاخه" : branch)
                    .lineLimit(1)
            }
        }
    }

    private var zipButton: some View {
        Button {
            Task { await downloadZip() }
        } label: {
            if downloadingZip {
                ProgressView()
            } else {
                Image(systemName: "arrow.down.doc")
            }
        }
        .disabled(downloadingZip || branch.isEmpty)
        .accessibilityLabel("دانلود ZIP مخزن")
    }

    @ViewBuilder
    private var filesContent: some View {
        if !loadedEntries && entries.isEmpty {
            VStack(spacing: 10) {
                ProgressView()
                    .controlSize(.large)
                Text("در حال خواندن فایل‌ها…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let entriesError, entries.isEmpty {
            ContentUnavailableView {
                Label("فایل‌ها نیومدن", systemImage: "exclamationmark.triangle")
            } description: {
                Text(entriesError)
            } actions: {
                Button("تلاش دوباره") {
                    Task { await loadEntries() }
                }
                .buttonStyle(.borderedProminent)
            }
        } else if entries.isEmpty {
            ContentUnavailableView(
                "این شاخه خالی است",
                systemImage: "folder",
                description: Text("فایلی برای نمایش نیست.")
            )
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
                await loadEntries()
            }
        }
    }

    private func loadRepo(force: Bool) async {
        if !force, repo != nil { return }
        loadingRepo = true
        errorText = nil
        do {
            let fetched = try await model.client.repository(owner: owner, name: name)
            repo = fetched
            if branch.isEmpty {
                branch = fetched.defaultBranch
            }
            loadingRepo = false
            await loadBranches()
            await loadEntries()
        } catch {
            loadingRepo = false
            errorText = error.localizedDescription
        }
    }

    private func loadBranches() async {
        do {
            let list = try await model.client.branches(owner: owner, name: name)
            branches = list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            if branch.isEmpty, let first = branches.first?.name {
                branch = first
            }
        } catch {
            branches = []
        }
    }

    private func switchBranch(to newBranch: String) {
        guard newBranch != branch else { return }
        branch = newBranch
        entries = []
        entriesError = nil
        loadedEntries = false
        Task { await loadEntries() }
    }

    private func loadEntries() async {
        guard !branch.isEmpty else { return }
        loadingEntries = true
        entriesError = nil
        do {
            let list = try await model.client.contents(owner: owner, name: name, path: "", ref: branch)
            entries = list.sorted { a, b in
                if a.isDirectory != b.isDirectory { return a.isDirectory }
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
        } catch {
            entriesError = error.localizedDescription
        }
        loadedEntries = true
        loadingEntries = false
    }

    private func downloadZip() async {
        guard !downloadingZip, !branch.isEmpty else { return }
        downloadingZip = true
        zipError = nil
        do {
            let data = try await model.client.downloadZipball(owner: owner, name: name, ref: branch)
            let url = try DownloadStore.save(data: data, fileName: "\(name)-\(branch).zip")
            savedZip = SavedFile(url: url)
        } catch {
            zipError = error.localizedDescription
        }
        downloadingZip = false
    }
}
