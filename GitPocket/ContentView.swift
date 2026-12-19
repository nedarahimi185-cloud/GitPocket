import SwiftUI

struct ContentView: View {
    @State private var model = AppModel()

    var body: some View {
        NavigationStack(path: $model.path) {
            Group {
                switch model.phase {
                case .loading:
                    LoadingView()
                case .signedOut:
                    SignInView()
                case .signedIn:
                    ReposView()
                }
            }
            .navigationDestination(for: Route.self) { route in
                destination(for: route)
            }
        }
        .environment(model)
        .task {
            await model.bootstrap()
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .repo(let owner, let name):
            RepoView(owner: owner, name: name)
        case .folder(let owner, let name, let branch, let path):
            FolderView(owner: owner, name: name, branch: branch, path: path)
        case .file(let owner, let name, let branch, let path):
            FileView(owner: owner, name: name, branch: branch, path: path)
        case .downloads:
            DownloadsView()
        }
    }
}

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("GitPocket")
                .font(.title2.bold())
            Text("در حال بررسی حسابت…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

#Preview {
    ContentView()
}
