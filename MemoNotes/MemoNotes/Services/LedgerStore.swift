import Foundation

final class LedgerStore: ObservableObject {
    @Published private(set) var records: [LedgerRecord] = []

    private let backing = JSONFileStore<LedgerRecord>(fileName: "ledgers.json")

    init() {
        records = backing.items.sorted { $0.date > $1.date || ($0.date == $1.date && $0.updatedAt > $1.updatedAt) }
    }

    func save(_ record: LedgerRecord) {
        var item = record
        item.updatedAt = Date()
        backing.save(item)
        sync()
    }

    func delete(_ record: LedgerRecord) {
        backing.remove(id: record.id)
        ImageFileStore.removeAll(record.imagePaths)
        sync()
    }

    private func sync() {
        records = backing.items.sorted { $0.date > $1.date || ($0.date == $1.date && $0.updatedAt > $1.updatedAt) }
    }
}
