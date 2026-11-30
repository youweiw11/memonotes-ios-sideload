import Foundation

struct HoldingRecord: Identifiable, Codable, Equatable {
    var id: UUID
    var symbol: String
    var name: String
    var action: String
    var price: Double
    var shares: Int
    var date: String
    var note: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        symbol: String = "",
        name: String = "",
        action: String = "buy",
        price: Double = 0,
        shares: Int = 0,
        date: String,
        note: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.symbol = symbol
        self.name = name
        self.action = action
        self.price = price
        self.shares = shares
        self.date = date
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
