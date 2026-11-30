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
            let storedName = existing?.name ?? ""
            let freshName = snapshot.name.contains("\u{FFFD}") ? "" : snapshot.name
            // 用户填写的名称优先，行情名称绝不覆盖。
            // 仅当本地没有名称、或旧名称已是乱码（含替换字符 U+FFFD）时，
            // 才用本次正确解码的行情名称填补/修正。
            let name: String
            if storedName.isEmpty || storedName.contains("\u{FFFD}") {
                name = freshName.isEmpty ? storedName : freshName
            } else {
                name = storedName
            }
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
