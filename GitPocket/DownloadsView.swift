import SwiftUI

struct DownloadsView: View {
    @State private var files: [URL] = []
    @State private var preview: SavedFile?

    var body: some View {
        Group {
            if files.isEmpty {
                ContentUnavailableView(
                    "چیزی دانلود نشده",
                    systemImage: "arrow.down.circle",
                    description: Text("هر فایلی که از مخزن‌ها یا انتشارها دانلود کنی، همین‌جا می‌مونه.")
                )
            } else {
                List {
                    ForEach(files, id: \.self) { file in
                        row(file)
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            DownloadStore.remove(files[index])
                        }
                        reload()
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("دانلودشده‌ها")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !files.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
        }
        .task {
            reload()
        }
        .onAppear {
            reload()
        }
        .sheet(item: $preview) { item in
            QuickLookPreview(url: item.url)
                .ignoresSafeArea()
        }
    }

    private func row(_ file: URL) -> some View {
        HStack(spacing: 10) {
            Image(systemName: FileIcon.symbol(for: file.lastPathComponent, isDirectory: false))
                .font(.title3)
                .foregroundStyle(FileIcon.color(for: file.lastPathComponent, isDirectory: false))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.lastPathComponent)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text(detail(file))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button {
                preview = SavedFile(url: file)
            } label: {
                Image(systemName: "eye")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityLabel("پیش‌نمایش")
            ShareLink(item: file) {
                Image(systemName: "square.and.arrow.up")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityLabel("ذخیره در فایل‌ها یا اشتراک‌گذاری")
        }
        .padding(.vertical, 2)
    }

    private func detail(_ file: URL) -> String {
        let size = ByteCountFormatter.string(fromByteCount: DownloadStore.size(of: file), countStyle: .file)
        if let date = DownloadStore.date(of: file) {
            return size + " • " + date.formatted(date: .abbreviated, time: .shortened)
        }
        return size
    }

    private func reload() {
        files = DownloadStore.files()
    }
}
