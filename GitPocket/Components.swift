import SwiftUI

struct SavedFile: Identifiable, Hashable {
    let id = UUID()
    let url: URL
}

struct SavedFileSheet: View {
    let file: SavedFile
    @Environment(\.dismiss) private var dismiss
    @State private var preview = false

    private var sizeText: String {
        ByteCountFormatter.string(fromByteCount: DownloadStore.size(of: file.url), countStyle: .file)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.green)
                    .padding(.top, 18)
                Text("دانلود شد")
                    .font(.title3.bold())
                Text(file.url.lastPathComponent)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                Text(sizeText)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 0)
                ShareLink(item: file.url) {
                    Label("ذخیره در فایل‌ها / اشتراک‌گذاری", systemImage: "square.and.arrow.up")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                Button {
                    preview = true
                } label: {
                    Label("پیش‌نمایش", systemImage: "eye")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding(20)
            .navigationTitle("دانلود")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("تمام") { dismiss() }
                }
            }
            .sheet(isPresented: $preview) {
                QuickLookPreview(url: file.url)
                    .ignoresSafeArea()
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct EntryRow: View {
    let entry: GHContent

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: FileIcon.symbol(for: entry.name, isDirectory: entry.isDirectory))
                .font(.title3)
                .foregroundStyle(FileIcon.color(for: entry.name, isDirectory: entry.isDirectory))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.subheadline)
                    .lineLimit(1)
                if !entry.isDirectory, let size = entry.size {
                    Text(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct RepoRow: View {
    let repo: GHRepo

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: repo.isPrivate ? "lock.fill" : "book.closed.fill")
                .font(.title3)
                .foregroundStyle(repo.isPrivate ? Color.orange : Color.accentColor)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(repo.name)
                        .font(.headline)
                        .lineLimit(1)
                    if repo.isPrivate {
                        Text("خصوصی")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.18), in: Capsule())
                    }
                }
                if let desc = repo.description, !desc.isEmpty {
                    Text(desc)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 10) {
                    Label(repo.owner.login, systemImage: "person")
                    if repo.stargazersCount > 0 {
                        Label("\(repo.stargazersCount)", systemImage: "star")
                    }
                    if let language = repo.language {
                        Text(language)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

enum FileIcon {
    static func symbol(for name: String, isDirectory: Bool) -> String {
        if isDirectory {
            return "folder.fill"
        }
        let ext = (name as NSString).pathExtension.lowercased()
        switch ext {
        case "swift":
            return "swift"
        case "md", "txt", "rtf":
            return "doc.text"
        case "json", "yml", "yaml", "xml", "plist", "toml":
            return "curlybraces"
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "svg":
            return "photo"
        case "zip", "ipa", "gz", "tar", "7z", "xcarchive":
            return "doc.zipper"
        case "pdf":
            return "doc.richtext"
        case "html", "htm", "css":
            return "globe"
        case "js", "ts", "py", "rb", "go", "c", "h", "cpp", "java", "kt", "sh":
            return "chevron.left.forwardslash.chevron.right"
        case "xcodeproj", "pbxproj":
            return "hammer"
        default:
            return "doc"
        }
    }

    static func color(for name: String, isDirectory: Bool) -> Color {
        if isDirectory {
            return Color.accentColor
        }
        let ext = (name as NSString).pathExtension.lowercased()
        switch ext {
        case "swift":
            return .orange
        case "md", "txt":
            return .blue
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "svg":
            return .purple
        case "zip", "ipa", "gz", "tar", "7z":
            return .green
        case "json", "yml", "yaml", "xml", "plist":
            return .teal
        default:
            return .secondary
        }
    }
}
