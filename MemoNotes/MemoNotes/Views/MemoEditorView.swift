import SwiftUI
import PhotosUI

struct MemoEditorView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var content: String
    @State private var pinned: Bool
    @State private var imagePaths: [String]
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var didSave = false

    private let original: Memo?
    private let originalPaths: [String]
    private let onSave: (Memo) -> Void

    init(memo: Memo?, onSave: @escaping (Memo) -> Void) {
        self.original = memo
        self.originalPaths = memo?.imagePaths ?? []
        self._title = State(initialValue: memo?.title ?? "")
        self._content = State(initialValue: memo?.content ?? "")
        self._pinned = State(initialValue: memo?.pinned ?? false)
        self._imagePaths = State(initialValue: memo?.imagePaths ?? [])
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

            Toggle("置顶这条备忘录", isOn: $pinned)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

            Divider()

            if !imagePaths.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(imagePaths, id: \.self) { path in
                            ZStack(alignment: .topTrailing) {
                                if let image = ImageFileStore.image(for: path) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 72, height: 72)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                } else {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.gray.opacity(0.15))
                                        .frame(width: 72, height: 72)
                                }
                                Button {
                                    removeImage(path)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.white)
                                        .background(Color.black.opacity(0.55))
                                        .clipShape(Circle())
                                }
                                .offset(x: 6, y: -6)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
            }

            PhotosPicker(selection: $pickerItems, maxSelectionCount: 9, matching: .images) {
                Label("添加图片（最多 9 张）", systemImage: "photo")
                    .font(.subheadline)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .disabled(imagePaths.count >= 9)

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
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    save()
                    dismiss()
                }
                .disabled(isEmpty)
            }
        }
        .onChange(of: pickerItems) { items in
            guard !items.isEmpty else { return }
            Task {
                for item in items {
                    var image: UIImage?
                    if let loaded = try? await item.loadTransferable(type: UIImage.self) {
                        image = loaded
                    } else if let data = try? await item.loadTransferable(type: Data.self) {
                        image = UIImage(data: data)
                    }
                    guard let image, let name = ImageFileStore.save(image: image) else { continue }
                    await MainActor.run {
                        if imagePaths.count < 9 {
                            imagePaths.append(name)
                        } else {
                            ImageFileStore.remove(name)
                        }
                    }
                }
                await MainActor.run { pickerItems = [] }
            }
        }
        .onDisappear {
            guard !didSave else { return }
            let added = imagePaths.filter { !originalPaths.contains($0) }
            ImageFileStore.removeAll(added)
        }
    }

    private var isEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        imagePaths.isEmpty
    }

    private func removeImage(_ path: String) {
        imagePaths.removeAll { $0 == path }
        ImageFileStore.remove(path)
    }

    private func save() {
        didSave = true
        let now = Date()
        let memo = Memo(
            id: original?.id ?? UUID(),
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            content: content,
            pinned: pinned,
            imagePaths: imagePaths,
            createdAt: original?.createdAt ?? now,
            updatedAt: now
        )
        onSave(memo)
    }
}
