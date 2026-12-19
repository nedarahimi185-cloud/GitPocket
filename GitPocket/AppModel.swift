import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    enum Phase {
        case loading
        case signedOut
        case signedIn
    }

    let client = GitHubClient()

    var phase: Phase = .loading
    var user: GHUser?
    var path: [Route] = []
    var signInError: String?
    var isSigningIn = false

    func bootstrap() async {
        guard let saved = TokenStore.load() else {
            phase = .signedOut
            return
        }
        await client.setToken(saved)
        do {
            let fetched = try await client.currentUser()
            user = fetched
            phase = .signedIn
            openAppRepoIfNeeded()
        } catch {
            TokenStore.delete()
            await client.setToken("")
            user = nil
            phase = .signedOut
            signInError = "ورود خودکار انجام نشد؛ دوباره توکن را وارد کن. (\(error.localizedDescription))"
        }
    }

    func signIn(rawToken: String) async {
        let token = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            signInError = "اول توکن گیت‌هاب را وارد کن"
            return
        }
        isSigningIn = true
        signInError = nil
        await client.setToken(token)
        do {
            let fetched = try await client.currentUser()
            TokenStore.save(token)
            user = fetched
            phase = .signedIn
            isSigningIn = false
            openAppRepoIfNeeded()
        } catch {
            await client.setToken(TokenStore.load() ?? "")
            isSigningIn = false
            signInError = error.localizedDescription
        }
    }

    func signOut() {
        TokenStore.delete()
        Task { await client.setToken("") }
        user = nil
        phase = .signedOut
        signInError = nil
        isSigningIn = false
        path = []
    }

    func openAppRepoIfNeeded() {
        guard phase == .signedIn, user != nil, path.isEmpty else { return }
        path = [.repo(owner: AppInfo.repoOwner, name: AppInfo.repoName)]
    }
}
