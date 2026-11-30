import Foundation

struct Memo: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var title: String
    var content: String
    var pinned: Bool
    var imagePaths: [String]
    let createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String = "",
        content: String = "",
        pinned: Bool = false,
        imagePaths: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.pinned = pinned
        self.imagePaths = imagePaths
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, content, pinned, imagePaths, createdAt, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        content = try container.decode(String.self, forKey: .content)
        pinned = try container.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        imagePaths = try container.decodeIfPresent([String].self, forKey: .imagePaths) ?? []
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(content, forKey: .content)
        try container.encode(pinned, forKey: .pinned)
        try container.encode(imagePaths, forKey: .imagePaths)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    /// 列表里显示的主标题：优先使用标题，其次取正文第一行。
    var displayTitle: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty {
            return trimmedTitle
        }

        let firstLine = content
            .split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        return firstLine.isEmpty ? "新备忘录" : firstLine
    }

    /// 列表里显示的摘要，换行折叠为空格。
    var preview: String {
        let body = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if body.isEmpty {
            return "没有附加文本"
        }
        return body.replacingOccurrences(of: "\n", with: " ")
    }

    var isEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        imagePaths.isEmpty
    }
}
