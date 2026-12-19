import SwiftUI

struct ReposView: View {
    @Environment(AppModel.self) private var model

    enum Mode: String, CaseIterable, Identifiable {
        case mine
        case starred

        var id: String { rawValue }
        var title: String {
            switch self {
            case .mine:
                return "مخزن‌های من"
            case .starred:
                return "ستاره‌دار"
            }
        }
    }

    @State private var mode: Mode = .mine
    @State private var repos: [GHRepo] = []
    @State private var starred: [GHRepo] = []
    @State private var loadingMine = false
    @State private var loadingStarred = false
    @State private var errorMine: String?
    @State private var errorStarred: String?
    @State private var search = ""

    private var loading: Bool {
        mode == .mine ? loadingMine : loadingStarred
    }

    private var errorText: String? {
        mode == .mine ? errorMine : errorStarred
    }

    private var source: [GHRepo] {
        mode == .mine ? repos : starred
    }

    private var filtered: [GHRepo] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return source }
        return source.filter { repo in
            repo.fullName.localizedCaseInsensitiveContains(query)
                || (repo.description ?? "").localizedCaseInsensitiveContains(query)
                || (repo.language ?? "").localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            accountHeader
            Picker("نوع مخزن‌ها", selection: $mode) {
                ForEach(Mode.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 8)

            content
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("GitPocket")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "جستجو در مخزن‌ها")
        .refreshable {
            await reload(force: true)
        }
        .task {
            await loadMine()
        }
        .task(id: mode) {
            if mode == .starred {
                await loadStarredIfNeeded()
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    model.path.append(.repo(owner: AppInfo.repoOwner, name: AppInfo.repoName))
                } label: {
                    Label("مخزن برنامه", systemImage: "shippingbox")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        model.path.append(.repo(owner: AppInfo.repoOwner, name: AppInfo.repoName))
                    } label: {
                        Label("مخزن همین برنامه", systemImage: "shippingbox.fill")
                    }
                    Button {
                        model.path.append(.downloads)
                    } label: {
                        Label("دانلودشده‌ها", systemImage: "arrow.down.circle")
                    }
                    Divider()
                    Button(role: .destructive) {
                        model.signOut()
                    } label: {
                        Label("خروج از حساب", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("بیشتر")
            }
        }
    }

    private var accountHeader: some View {
        HStack(spacing: 12) {
            AsyncImage(url: model.user?.avatarURL) { image in
                image
                    .resizable()
                    .scaledToFill()
            } placeholder: {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.tertiary)
            }
            .frame(width: 42, height: 42)
            .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(model.user?.name ?? model.user?.login ?? "حساب گیت‌هاب")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("@\(model.user?.login ?? "")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private var content: some View {
        if loading && source.isEmpty {
            VStack(spacing: 10) {
                ProgressView()
                    .controlSize(.large)
                Text("در حال گرفتن مخزن‌ها…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorText, source.isEmpty {
            ContentUnavailableView {
                Label("مخزن‌ها نیومدن", systemImage: "exclamationmark.triangle")
            } description: {
                Text(errorText)
            } actions: {
                Button("تلاش دوباره") {
                    Task { await reload(force: true) }
                }
                .buttonStyle(.borderedProminent)
            }
        } else {
            list
        }
    }

    private var list: some View {
        List {
            if mode == .mine {
                Section {
                    Button {
                        model.path.append(.repo(owner: AppInfo.repoOwner, name: AppInfo.repoName))
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "shippingbox.fill")
                                .font(.title3)
                                .foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("مخزن همین برنامه")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(AppInfo.repoFullName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                } header: {
                    Text("GitPocket")
                }

                Section {
                    if filtered.isEmpty {
                        emptyRow
                    } else {
                        ForEach(filtered) { repo in
                            NavigationLink(value: Route.repo(owner: repo.owner.login, name: repo.name)) {
                                RepoRow(repo: repo)
                            }
                        }
                    }
                } header: {
                    Text("مخزن‌ها")
                }
            } else {
                Section {
                    if filtered.isEmpty {
                        emptyRow
                    } else {
                        ForEach(filtered) { repo in
                            NavigationLink(value: Route.repo(owner: repo.owner.login, name: repo.name)) {
                                RepoRow(repo: repo)
                            }
                        }
                    }
                } header: {
                    Text("مخزن‌های ستاره‌دار")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private var emptyRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "tray")
                .foregroundStyle(.secondary)
            Text(emptyText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }

    private var emptyText: String {
        if !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "مخزنی با این جستجو پیدا نشد"
        }
        return mode == .mine ? "مخزنی پیدا نشد" : "هنوز مخزنی را ستاره نکردی"
    }

    private func loadMine() async {
        guard repos.isEmpty, !loadingMine else { return }
        loadingMine = true
        errorMine = nil
        do {
            repos = try await model.client.repositories()
        } catch {
            errorMine = error.localizedDescription
        }
        loadingMine = false
    }

    private func loadStarredIfNeeded() async {
        guard starred.isEmpty, !loadingStarred else { return }
        loadingStarred = true
        errorStarred = nil
        do {
            starred = try await model.client.starredRepositories()
        } catch {
            errorStarred = error.localizedDescription
        }
        loadingStarred = false
    }

    private func reload(force: Bool) async {
        switch mode {
        case .mine:
            guard force || repos.isEmpty, !loadingMine else { return }
            loadingMine = true
            errorMine = nil
            do {
                repos = try await model.client.repositories()
            } catch {
                errorMine = error.localizedDescription
            }
            loadingMine = false
        case .starred:
            guard force || starred.isEmpty, !loadingStarred else { return }
            loadingStarred = true
            errorStarred = nil
            do {
                starred = try await model.client.starredRepositories()
            } catch {
                errorStarred = error.localizedDescription
            }
            loadingStarred = false
        }
    }
}
