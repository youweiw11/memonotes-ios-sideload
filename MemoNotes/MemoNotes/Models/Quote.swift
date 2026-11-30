import Foundation

struct Quote: Identifiable, Codable, Equatable {
    var symbol: String
    var name: String
    var feeRate: Double
    var priceNow: Double
    var prevClose: Double
    var updatedAt: Date

    var id: String { symbol }

    init(
        symbol: String,
        name: String = "",
        feeRate: Double = 0,
        priceNow: Double = 0,
        prevClose: Double = 0,
        updatedAt: Date = Date()
    ) {
        self.symbol = symbol
        self.name = name
        self.feeRate = feeRate
        self.priceNow = priceNow
        self.prevClose = prevClose
        self.updatedAt = updatedAt
    }
}
