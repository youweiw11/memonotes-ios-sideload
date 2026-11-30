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

    /// 用网络行情覆盖现价/昨收，保留用户自己设置的费率与名称。
    func applyQuotes(_ snapshots: [QuoteSnapshot]) {
        for snapshot in snapshots {
            let existing = quote(for: snapshot.symbol)
            let name = snapshot.name.isEmpty ? (existing?.name ?? "") : snapshot.name
            let item = Quote(
                symbol: snapshot.symbol,
                name: name,
                feeRate: existing?.feeRate ?? 0,
                priceNow: snapshot.price,
                prevClose: snapshot.prevClose,
                updatedAt: Date()
            )
            save(quote: item)
        }
    }

    private func sync() {
        records = recordBacking.items.sorted { $0.date > $1.date || ($0.date == $1.date && $0.updatedAt > $1.updatedAt) }
        quotes = quoteBacking.items
    }
}
