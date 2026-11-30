import Foundation

final class WaterStore: ObservableObject {
    @Published private(set) var records: [WaterRecord] = []

    private let backing = JSONFileStore<WaterRecord>(fileName: "water.json")

    init() {
        records = backing.items.sorted { $0.createdAt > $1.createdAt }
    }

    func add(amount: Int, date: String, note: String = "") {
        let record = WaterRecord(amount: amount, date: date, note: note)
        backing.save(record)
        sync()
    }

    func delete(_ record: WaterRecord) {
        backing.remove(id: record.id)
        sync()
    }

    private func sync() {
        records = backing.items.sorted { $0.createdAt > $1.createdAt }
    }
}
