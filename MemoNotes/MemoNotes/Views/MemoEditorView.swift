import SwiftUI

struct MemoEditorView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var content: String

    private let original: Memo?
    private let onSave: (Memo) -> Void

    init(memo: Memo?, onSave: @escaping (Memo) -> Void) {
        self.original = memo
        self._title = State(initialValue: memo?.title ?? "")
        self._content = State(initialValue: memo?.content ?? "")
        self.onSave = onSave
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("标题（可选）", text: $title)
                .font(.title2.weight(.semibold))
                .textFieldStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 10)

            Divider()

            TextEditor(text: $content)
                .font(.body)
                .padding(.horizontal, 12)
                .padding(.top, 8)

            Spacer(minLength: 0)
        }
        .navigationTitle(original == nil ? "新建备忘录" : "编辑备忘录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    save()
                    dismiss()
                }
                .disabled(isEmpty)
            }
        }
    }

    private var isEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save() {
        let now = Date()
        let memo = Memo(
            id: original?.id ?? UUID(),
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            content: content,
            createdAt: original?.createdAt ?? now,
            updatedAt: now
        )
        onSave(memo)
    }
}
