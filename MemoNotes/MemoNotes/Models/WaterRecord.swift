import Foundation

struct WaterRecord: Identifiable, Codable, Equatable {
    var id: UUID
    var amount: Int
    var date: String
    var note: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        amount: Int = 0,
        date: String,
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.amount = amount
        self.date = date
        self.note = note
        self.createdAt = createdAt
    }
}
