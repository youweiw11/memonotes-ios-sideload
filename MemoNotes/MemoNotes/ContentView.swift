import SwiftUI

struct ContentView: View {
    @State private var searchText = ""
    @State private var showingEditor = false
    @State private var editingMemo: Memo?

    var body: some View {
        NavigationStack {
            MemoListView(
                searchText: $searchText,
                showingEditor: $showingEditor,
                editingMemo: $editingMemo
            )
            .searchable(text: $searchText, prompt: "搜索标题或正文")
        }
    }
}
