import Foundation

struct LedgerRecord: Identifiable, Codable, Equatable, Hashable {
    var id: UUID
    var type: String
    var amount: Double
    var category: String
    var note: String
    var date: String
    var imagePaths: [String]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        type: String = "expense",
        amount: Double = 0,
        category: String = "其他",
        note: String = "",
        date: String,
        imagePaths: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.amount = amount
        self.category = category
        self.note = note
        self.date = date
        self.imagePaths = imagePaths
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, amount, category, note, date, imagePaths, createdAt, updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        type = try c.decode(String.self, forKey: .type)
        amount = try c.decode(Double.self, forKey: .amount)
        category = try c.decode(String.self, forKey: .category)
        note = try c.decode(String.self, forKey: .note)
        date = try c.decode(String.self, forKey: .date)
        imagePaths = try c.decodeIfPresent([String].self, forKey: .imagePaths) ?? []
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(type, forKey: .type)
        try c.encode(amount, forKey: .amount)
        try c.encode(category, forKey: .category)
        try c.encode(note, forKey: .note)
        try c.encode(date, forKey: .date)
        try c.encode(imagePaths, forKey: .imagePaths)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(updatedAt, forKey: .updatedAt)
    }
}
