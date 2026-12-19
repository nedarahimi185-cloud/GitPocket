import Foundation

final class GitHubRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        var next = request
        if next.url?.host != "api.github.com" {
            next.setValue(nil, forHTTPHeaderField: "Authorization")
        }
        completionHandler(next)
    }
}

private struct GHErrorBody: Decodable {
    let message: String?
}

actor GitHubClient {
    private var token = ""
    private let session: URLSession
    private let decoder: JSONDecoder

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 900
        config.waitsForConnectivity = false
        config.httpAdditionalHeaders = ["User-Agent": "GitPocket"]
        let delegate = GitHubRedirectDelegate()
        self.session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    func setToken(_ newToken: String) {
        token = newToken
    }

    // MARK: - Helpers

    private func enc(_ segment: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return segment.addingPercentEncoding(withAllowedCharacters: allowed) ?? segment
    }

    private func encodeContentsPath(_ path: String) -> String {
        path.split(separator: "/", omittingEmptySubsequences: true)
            .map { enc(String($0)) }
            .joined(separator: "/")
    }

    private func makeURL(encodedPath: String, query: [URLQueryItem] = []) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.github.com"
        components.percentEncodedPath = encodedPath.hasPrefix("/") ? encodedPath : "/" + encodedPath
        if !query.isEmpty {
            components.queryItems = query
        }
        return components.url ?? URL(string: "https://api.github.com")!
    }

    private func repoBase(owner: String, name: String) -> String {
        "/repos/\(enc(owner))/\(enc(name))"
    }

    private func send(_ url: URL, accept: String = "application/vnd.github+json") async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue(accept, forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw GitHubError.message("اتصال به گیت‌هاب برقرار نشد: \(error.localizedDescription)")
        }
        guard let http = response as? HTTPURLResponse else {
            throw GitHubError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(GHErrorBody.self, from: data))?.message
            throw GitHubError.api(status: http.statusCode, message: message ?? "بدون توضیح")
        }
        return data
    }

    private func get<T: Decodable>(
        _ encodedPath: String,
        query: [URLQueryItem] = [],
        accept: String = "application/vnd.github+json"
    ) async throws -> T {
        let url = makeURL(encodedPath: encodedPath, query: query)
        let data = try await send(url, accept: accept)
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw GitHubError.message("خطا در خواندن پاسخ گیت‌هاب")
        }
    }

    // MARK: - Endpoints

    func currentUser() async throws -> GHUser {
        try await get("/user")
    }

    func repositories() async throws -> [GHRepo] {
        try await get("/user/repos", query: [
            URLQueryItem(name: "per_page", value: "100"),
            URLQueryItem(name: "sort", value: "updated"),
            URLQueryItem(name: "affiliation", value: "owner,collaborator,organization_member")
        ])
    }

    func starredRepositories() async throws -> [GHRepo] {
        try await get("/user/starred", query: [URLQueryItem(name: "per_page", value: "100")])
    }

    func repository(owner: String, name: String) async throws -> GHRepo {
        try await get(repoBase(owner: owner, name: name))
    }

    func branches(owner: String, name: String) async throws -> [GHBranch] {
        try await get(
            repoBase(owner: owner, name: name) + "/branches",
            query: [URLQueryItem(name: "per_page", value: "100")]
        )
    }

    func contents(owner: String, name: String, path: String, ref: String) async throws -> [GHContent] {
        let encodedContents = encodeContentsPath(path)
        let endpoint = repoBase(owner: owner, name: name) + "/contents" + (encodedContents.isEmpty ? "" : "/" + encodedContents)
        let query = ref.isEmpty ? [] : [URLQueryItem(name: "ref", value: ref)]
        let url = makeURL(encodedPath: endpoint, query: query)
        let data = try await send(url)
        if let list = try? decoder.decode([GHContent].self, from: data) {
            return list
        }
        if let single = try? decoder.decode(GHContent.self, from: data) {
            return [single]
        }
        throw GitHubError.message("خطا در خواندن محتوای مخزن")
    }

    func releases(owner: String, name: String) async throws -> [GHRelease] {
        try await get(
            repoBase(owner: owner, name: name) + "/releases",
            query: [URLQueryItem(name: "per_page", value: "50")]
        )
    }

    func downloadRaw(owner: String, name: String, path: String, ref: String) async throws -> Data {
        let endpoint = repoBase(owner: owner, name: name) + "/contents/" + encodeContentsPath(path)
        let query = ref.isEmpty ? [] : [URLQueryItem(name: "ref", value: ref)]
        let url = makeURL(encodedPath: endpoint, query: query)
        return try await send(url, accept: "application/vnd.github.raw+json")
    }

    func downloadAsset(owner: String, name: String, assetID: Int) async throws -> Data {
        let url = makeURL(encodedPath: repoBase(owner: owner, name: name) + "/releases/assets/\(assetID)")
        return try await send(url, accept: "application/octet-stream")
    }

    func downloadZipball(owner: String, name: String, ref: String) async throws -> Data {
        let endpoint = repoBase(owner: owner, name: name) + "/zipball/" + enc(ref)
        return try await send(makeURL(encodedPath: endpoint), accept: "application/zip")
    }
}
