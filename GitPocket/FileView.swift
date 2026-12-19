import SwiftUI
import UIKit

struct FileView: View {
    let owner: String
    let name: String
    let branch: String
    let path: String
    @Environment(AppModel.self) private var model

    @State private var info: GHContent?
    @State private var loadedInfo = false
    @State private var infoError: String?

    @State private var downloading = false
    @State private var downloadError: String?
    @State private var savedFile: SavedFile?

    private var fileName: String {
        info?.name ?? (path as NSString).lastPathComponent
    }

    var body: some View {
        Group {
            if let info {
                content(info)
            } else if !loadedInfo {
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.large)
                    Text("در حال خواندن فایل…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView {
                    Label("فایل باز نشد", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(infoError ?? "مشکلی پیش اومد")
                } actions: {
                    Button("تلاش دوباره") {
                        Task { await loadInfo() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(fileName)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadInfo()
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

    private func content(_ info: GHContent) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                fileCard(info)
                previewCard(info)
                downloadCard
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func fileCard(_ info: GHContent) -> some View {
        let color = FileIcon.color(for: fileName, isDirectory: false)
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: FileIcon.symbol(for: fileName, isDirectory: false))
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 48, height: 48)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(fileName)
                    .font(.headline)
                    .lineLimit(2)
                Text(path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                HStack(spacing: 10) {
                    if let size = info.size {
                        Label(
                            ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file),
                            systemImage: "externaldrive"
                        )
                    }
                    Label(branch, systemImage: "arrow.triangle.branch")
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func previewCard(_ info: GHContent) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("پیش‌نمایش")
                .font(.subheadline.weight(.semibold))
            if let data = decodedContent(info) {
                if let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else if let text = String(data: data, encoding: .utf8), !text.isEmpty, !containsNul(data) {
                    textPreview(text)
                } else {
                    Text("فایل باینری است؛ برای دیدنش دانلودش کن.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else if let size = info.size, size > 1_000_000 {
                Text("حجم فایل بیشتر از ۱ مگابایته؛ پیش‌نمایش توی برنامه نیست. دانلودش کن.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("برای این فایل پیش‌نمایشی نیست. دانلودش کن.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func textPreview(_ text: String) -> some View {
        let limit = 20_000
        let shown = text.count > limit ? String(text.prefix(limit)) : text
        VStack(alignment: .leading, spacing: 8) {
            Text(shown)
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            if text.count > limit {
                Text("فقط بخش اول فایل نمایش داده شده؛ برای دیدن همه‌اش دانلودش کن.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var downloadCard: some View {
        VStack(spacing: 10) {
            if downloading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("داره دانلود می‌شه…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            } else {
                Button {
                    Task { await downloadFile() }
                } label: {
                    Label("دانلود فایل", systemImage: "arrow.down.circle.fill")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            Text("فایل توی «دانلودشده‌ها» ذخیره می‌شه و با «ذخیره در فایل‌ها» می‌تونی هر جایی بذاریش.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func loadInfo() async {
        if info != nil { return }
        infoError = nil
        do {
            let list = try await model.client.contents(owner: owner, name: name, path: path, ref: branch)
            info = list.first
            if info == nil {
                infoError = "فایل پیدا نشد"
            }
        } catch {
            infoError = error.localizedDescription
        }
        loadedInfo = true
    }

    private func downloadFile() async {
        guard !downloading else { return }
        downloading = true
        downloadError = nil
        do {
            let data = try await model.client.downloadRaw(owner: owner, name: name, path: path, ref: branch)
            let url = try DownloadStore.save(data: data, fileName: fileName)
            savedFile = SavedFile(url: url)
        } catch {
            downloadError = error.localizedDescription
        }
        downloading = false
    }

    private func decodedContent(_ info: GHContent) -> Data? {
        guard let content = info.content, !content.isEmpty else { return nil }
        if let encoding = info.encoding, encoding != "base64" {
            return nil
        }
        return Data(base64Encoded: content, options: .ignoreUnknownCharacters)
    }

    private func containsNul(_ data: Data) -> Bool {
        data.contains(0)
    }
}
