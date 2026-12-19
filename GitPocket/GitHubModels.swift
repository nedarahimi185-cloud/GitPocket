import Foundation

struct GHUser: Codable, Identifiable, Hashable {
    let login: String
    let id: Int
    let name: String?
    let avatarURL: URL?

    enum CodingKeys: String, CodingKey {
        case login, id, name
        case avatarURL = "avatar_url"
    }
}

struct GHOwner: Codable, Hashable {
    let login: String
    let avatarURL: URL?

    enum CodingKeys: String, CodingKey {
        case login
        case avatarURL = "avatar_url"
    }
}

struct GHRepo: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let fullName: String
    let owner: GHOwner
    let isPrivate: Bool
    let description: String?
    let defaultBranch: String
    let stargazersCount: Int
    let language: String?
    let updatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, name, owner, description, language
        case fullName = "full_name"
        case isPrivate = "private"
        case defaultBranch = "default_branch"
        case stargazersCount = "stargazers_count"
        case updatedAt = "updated_at"
    }
}

struct GHBranch: Codable, Identifiable, Hashable {
    let name: String
    let isProtected: Bool?

    var id: String { name }

    enum CodingKeys: String, CodingKey {
        case name
        case isProtected = "protected"
    }
}

struct GHContent: Codable, Identifiable, Hashable {
    let name: String
    let path: String
    let sha: String
    let type: String
    let size: Int?
    let content: String?
    let encoding: String?

    var id: String { path + "|" + type }
    var isDirectory: Bool { type == "dir" }

    enum CodingKeys: String, CodingKey {
        case name, path, sha, type, size, content, encoding
    }
}

struct GHRelease: Codable, Identifiable, Hashable {
    let id: Int
    let tagName: String
    let name: String?
    let body: String?
    let publishedAt: Date?
    let assets: [GHAsset]

    enum CodingKeys: String, CodingKey {
        case id, name, body, assets
        case tagName = "tag_name"
        case publishedAt = "published_at"
    }
}

struct GHAsset: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let size: Int
}

enum Route: Hashable {
    case repo(owner: String, name: String)
    case folder(owner: String, name: String, branch: String, path: String)
    case file(owner: String, name: String, branch: String, path: String)
    case downloads
}

enum AppInfo {
    static let repoOwner = "nedarahimi185-cloud"
    static let repoName = "GitPocket"
    static let repoFullName = repoOwner + "/" + repoName
    static let tokenPageURL = URL(string: "https://github.com/settings/tokens/new?scopes=repo&description=GitPocket")!
    static let releasePageURL = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/latest")!
}

enum GitHubError: LocalizedError {
    case invalidResponse
    case api(status: Int, message: String)
    case message(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "پاسخ نامعتبر از گیت‌هاب"
        case .api(let status, let message):
            switch status {
            case 401:
                return "توکن نامعتبر است یا منقضی شده (\(message))"
            case 403:
                return "دسترسی رد شد یا به محدودیت درخواست خوردیم (\(message))"
            case 404:
                return "پیدا نشد؛ شاید دسترسی نداری (\(message))"
            default:
                return "خطای گیت‌هاب (\(status)): \(message)"
            }
        case .message(let text):
            return text
        }
    }
}
