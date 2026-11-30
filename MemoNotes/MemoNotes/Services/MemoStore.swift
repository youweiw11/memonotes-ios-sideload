import Foundation
import Combine

final class MemoStore: ObservableObject {
    @Published private(set) var memos: [Memo] = []

    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileURL: URL? = nil) {
        if let fileURL = fileURL {
            self.fileURL = fileURL
        } else {
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            self.fileURL = documents.appendingPathComponent("memos.json")
        }

        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        load()
    }

    /// 新增或更新一条备忘录；保存时会刷新 updatedAt。
    func save(_ memo: Memo) {
        var updated = memo
        updated.updatedAt = Date()

        if let index = memos.firstIndex(where: { $0.id == updated.id }) {
            memos[index] = updated
        } else {
            memos.insert(updated, at: 0)
        }
        persist()
    }

    func delete(_ memo: Memo) {
        memos.removeAll { $0.id == memo.id }
        ImageFileStore.removeAll(memo.imagePaths)
        persist()
    }

    func togglePin(_ memo: Memo) {
        guard let index = memos.firstIndex(where: { $0.id == memo.id }) else { return }
        memos[index].pinned.toggle()
        memos[index].updatedAt = Date()
        persist()
    }

    /// 置顶优先，再按更新时间倒序排列，供界面展示。
    func sortedMemos() -> [Memo] {
        memos.sorted { lhs, rhs in
            if lhs.pinned != rhs.pinned { return lhs.pinned }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }

        do {
            let data = try Data(contentsOf: fileURL)
            memos = try decoder.decode([Memo].self, from: data)
                .sorted { $0.updatedAt > $1.updatedAt }
        } catch {
            print("加载备忘录失败: \(error.localizedDescription)")
        }
    }

    private func persist() {
        do {
            let data = try encoder.encode(memos)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("保存备忘录失败: \(error.localizedDescription)")
        }
    }
}
