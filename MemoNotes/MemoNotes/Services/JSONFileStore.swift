import Foundation

final class JSONFileStore<T: Codable & Identifiable>: ObservableObject where T.ID: Codable {
    @Published private(set) var items: [T] = []

    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileName: String) {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.fileURL = documents.appendingPathComponent(fileName)
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        load()
    }

    func save(_ item: T) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index] = item
        } else {
            items.insert(item, at: 0)
        }
        persist()
    }

    func remove(id: T.ID) {
        items.removeAll { $0.id == id }
        persist()
    }

    func replaceAll(_ newItems: [T]) {
        items = newItems
        persist()
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            items = try decoder.decode([T].self, from: data)
        } catch {
            print("加载 \(fileURL.lastPathComponent) 失败: \(error.localizedDescription)")
        }
    }

    private func persist() {
        do {
            let data = try encoder.encode(items)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("保存 \(fileURL.lastPathComponent) 失败: \(error.localizedDescription)")
        }
    }
}
