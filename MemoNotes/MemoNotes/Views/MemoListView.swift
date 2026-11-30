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
            MemoEditorView(memo: memo) { updated in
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
