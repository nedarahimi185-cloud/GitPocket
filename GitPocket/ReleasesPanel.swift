import SwiftUI

struct ReleasesPanel: View {
    let owner: String
    let name: String
    @Environment(AppModel.self) private var model

    @State private var releases: [GHRelease] = []
    @State private var loading = false
    @State private var loaded = false
    @State private var errorText: String?
    @State private var downloadingID: Int?
    @State private var downloadError: String?
    @State private var savedFile: SavedFile?

    var body: some View {
        Group {
            if !loaded && releases.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.large)
                    Text("در حال گرفتن انتشارها…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorText, releases.isEmpty {
                ContentUnavailableView {
                    Label("انتشارها نیومدن", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorText)
                } actions: {
                    Button("تلاش دوباره") {
                        Task { await load(force: true) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else if releases.isEmpty {
                ContentUnavailableView(
                    "انتشاری نیست",
                    systemImage: "tag",
                    description: Text("هنوز نسخه‌ای برای این مخزن منتشر نشده.")
                )
            } else {
                List(releases) { release in
                    Section {
                        releaseRow(release)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .refreshable {
                    await load(force: true)
                }
            }
        }
        .task {
            await load(force: false)
        }
        .alert("دانلود نشد", isPresented: Binding(
            get: { downloadError != nil },
            set: { if !$0 { downloadError = nil } }
        )) {
            Button("باشه", role: .cancel) {}
        } message: {
            Text(downloadError ?? "")
        }
        .sheet(item: $savedFile) { file in
            SavedFileSheet(file: file)
        }
    }

    @ViewBuilder
    private func releaseRow(_ release: GHRelease) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "tag.fill")
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
                Text(release.tagName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                if let title = release.name, !title.isEmpty, title != release.tagName {
                    Text("— \(title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            if let date = release.publishedAt {
                Text(date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            if let body = release.body, !body.isEmpty {
                Text(body)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(5)
                    .textSelection(.enabled)
            }
            if release.assets.isEmpty {
                Text("فایلی ضمیمه نشده")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                ForEach(release.assets) { asset in
                    assetRow(asset)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func assetRow(_ asset: GHAsset) -> some View {
        HStack(spacing: 10) {
            Image(systemName: FileIcon.symbol(for: asset.name, isDirectory: false))
                .foregroundStyle(FileIcon.color(for: asset.name, isDirectory: false))
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(asset.name)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text(ByteCountFormatter.string(fromByteCount: Int64(asset.size), countStyle: .file))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if downloadingID == asset.id {
                ProgressView()
            } else {
                Button {
                    Task { await download(asset) }
                } label: {
                    Image(systemName: "arrow.down.circle")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(downloadingID != nil)
                .accessibilityLabel("دانلود \(asset.name)")
            }
        }
        .padding(.vertical, 2)
    }

    private func load(force: Bool) async {
        if !force, loaded { return }
        loading = true
        errorText = nil
        do {
            releases = try await model.client.releases(owner: owner, name: name)
        } catch {
            if releases.isEmpty {
                errorText = error.localizedDescription
            }
        }
        loaded = true
        loading = false
    }

    private func download(_ asset: GHAsset) async {
        guard downloadingID == nil else { return }
        downloadingID = asset.id
        downloadError = nil
        do {
            let data = try await model.client.downloadAsset(owner: owner, name: name, assetID: asset.id)
            let url = try DownloadStore.save(data: data, fileName: asset.name)
            savedFile = SavedFile(url: url)
        } catch {
            downloadError = error.localizedDescription
        }
        downloadingID = nil
    }
}
