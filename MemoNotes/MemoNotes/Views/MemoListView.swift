import SwiftUI

struct MemoListView: View {
    @EnvironmentObject private var store: MemoStore

    @State private var searchText = ""
    @State private var showingEditor = false
    @State private var editingMemo: Memo?

    private var filteredMemos: [Memo] {
        let source = store.sortedMemos()
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return source }

        return source.filter { memo in
            memo.title.localizedCaseInsensitiveContains(query) ||
            memo.content.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        Group {
            if filteredMemos.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(filteredMemos) { memo in
                        NavigationLink(value: memo) {
                            MemoRow(memo: memo)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                store.delete(memo)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                            Button {
                                store.togglePin(memo)
                            } label: {
                                Label(memo.pinned ? "取消置顶" : "置顶", systemImage: memo.pinned ? "pin.slash" : "pin")
                            }
                            .tint(.orange)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("备忘录")
        .searchable(text: $searchText, prompt: "搜索标题或正文")
        .navigationDestination(for: Memo.self) { memo in
            MemoDetailView(memo: memo) { updated in
                store.save(updated)
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    editingMemo = nil
                    showingEditor = true
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("新建备忘录")
            }
        }
        .sheet(isPresented: $showingEditor, onDismiss: { editingMemo = nil }) {
            NavigationStack {
                MemoEditorView(memo: editingMemo) { memo in
                    store.save(memo)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: searchText.isEmpty ? "note.text" : "magnifyingglass")
                .font(.system(size: 52))
                .foregroundStyle(.secondary)

            Text(searchText.isEmpty ? "还没有备忘录" : "没有找到匹配的备忘录")
                .font(.headline)

            Text(searchText.isEmpty ? "点按右上角的铅笔图标新建一条。" : "换个关键词再试试。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
    }
}

private struct MemoRow: View {
    let memo: Memo

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if memo.pinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
                Text(memo.displayTitle)
                    .font(.headline)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text(memo.updatedAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text(memo.preview)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            if !memo.imagePaths.isEmpty {
                HStack(spacing: 6) {
                    ForEach(memo.imagePaths.prefix(3), id: \.self) { path in
                        if let image = ImageFileStore.image(for: path) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    if memo.imagePaths.count > 3 {
                        Text("+\(memo.imagePaths.count - 3)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 3)
    }
}

// MARK: - 查看模式（只读详情）

private struct MemoDetailView: View {
    @EnvironmentObject private var store: MemoStore
    @Environment(\.dismiss) private var dismiss

    let memo: Memo
    let onSave: (Memo) -> Void

    @State private var showEditor = false
    @State private var showDeleteConfirm = false
    @State private var viewerImages: [UIImage]?
    @State private var viewerIndex = 0

    /// 从 store 读取最新记录，编辑保存后详情会自动刷新。
    private var current: Memo {
        store.memos.first { $0.id == memo.id } ?? memo
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if current.pinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                        Text(current.displayTitle)
                            .font(.title3.weight(.semibold))
                    }
                    Text("更新于 \(current.updatedAt.formatted(date: .abbreviated, time: .shortStyle))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }

            Section("正文") {
                if current.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("（无正文）")
                        .foregroundStyle(.secondary)
                } else {
                    Text(current.content)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if !current.imagePaths.isEmpty {
                Section("图片（\(current.imagePaths.count)）") {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3),
                        spacing: 8
                    ) {
                        ForEach(Array(current.imagePaths.enumerated()), id: \.offset) { index, path in
                            if let image = ImageFileStore.image(for: path) {
                                Button {
                                    openViewer(at: index)
                                } label: {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(height: 90)
                                        .frame(maxWidth: .infinity)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    Text("点按图片可放大查看")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    HStack {
                        Spacer()
                        Text("删除备忘录")
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle("备忘录详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("编辑") { showEditor = true }
            }
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                MemoEditorView(memo: current) { updated in
                    onSave(updated)
                }
            }
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { viewerImages != nil },
                set: { if !$0 { viewerImages = nil } }
            )
        ) {
            if let images = viewerImages {
                PhotoViewer(images: images, initialIndex: viewerIndex)
            }
        }
        .confirmationDialog("删除这条备忘录？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                store.delete(current)
                dismiss()
            }
            Button("取消", role: .cancel) {}
        }
    }

    private func openViewer(at index: Int) {
        let images = current.imagePaths.compactMap { ImageFileStore.image(for: $0) }
        guard !images.isEmpty else { return }
        viewerImages = images
        viewerIndex = min(index, images.count - 1)
    }
}
