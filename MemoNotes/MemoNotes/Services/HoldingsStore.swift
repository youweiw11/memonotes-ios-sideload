import Foundation

final class HoldingsStore: ObservableObject {
    @Published private(set) var records: [HoldingRecord] = []
    @Published private(set) var quotes: [Quote] = []

    private let recordBacking = JSONFileStore<HoldingRecord>(fileName: "holdings.json")
    private let quoteBacking = JSONFileStore<Quote>(fileName: "quotes.json")

    init() {
        sync()
    }

    func save(record: HoldingRecord) {
        var item = record
        item.updatedAt = Date()
        recordBacking.save(item)
        sync()
    }

    func delete(record: HoldingRecord) {
        recordBacking.remove(id: record.id)
        sync()
    }

    func save(quote: Quote) {
        var item = quote
        item.updatedAt = Date()
        quoteBacking.save(item)
        sync()
    }

    func quote(for symbol: String) -> Quote? {
        quotes.first { $0.symbol == symbol }
    }

    private func sync() {
        records = recordBacking.items.sorted { $0.date > $1.date || ($0.date == $1.date && $0.updatedAt > $1.updatedAt) }
        quotes = quoteBacking.items
    }
}
