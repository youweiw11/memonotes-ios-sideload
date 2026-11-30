import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var memoStore: MemoStore
    @StateObject private var ledgerStore = LedgerStore()
    @StateObject private var waterStore = WaterStore()
    @StateObject private var holdingsStore = HoldingsStore()

    private let tools: [ToolItem] = [
        ToolItem(key: "ledger", name: "记账本", desc: "记录每日收支，自动汇总月度账目", icon: "book.closed", color: .blue),
        ToolItem(key: "holdings", name: "资本分析", desc: "记录股票买卖，自动核算成本与盈亏", icon: "chart.line.uptrend.xyaxis", color: .pink),
        ToolItem(key: "water", name: "喝水吧", desc: "快捷记录每日饮水，养成喝水好习惯", icon: "drop.fill", color: .cyan),
        ToolItem(key: "memo", name: "备忘录", desc: "随手记下待办与灵感，支持置顶和图片", icon: "note.text", color: .orange),
        ToolItem(key: "image", name: "图片处理", desc: "去阴影、转黑白，生成适合打印的图片", icon: "photo.on.rectangle", color: .green),
        ToolItem(key: "dice", name: "摇一摇", desc: "晃动手机摇骰子，停下看点数", icon: "dice", color: .purple)
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("MY TOOLBOX")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("我的百宝箱")
                            .font(.largeTitle.weight(.bold))
                        Text("把日常记录、持仓核算和图片工具装进同一个 App。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }

                Section("常用工具") {
                    ForEach(tools) { tool in
                        NavigationLink(value: tool.key) {
                            ToolRow(tool: tool)
                        }
                    }
                }

                Section {
                    Text("账本、备忘、持仓、饮水保存在本机；图片处理与摇一摇不需要账号。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("百宝箱")
            .navigationDestination(for: String.self) { key in
                destination(for: key)
            }
        }
        .environmentObject(ledgerStore)
        .environmentObject(waterStore)
        .environmentObject(holdingsStore)
    }

    @ViewBuilder
    private func destination(for key: String) -> some View {
        switch key {
        case "ledger": LedgerView()
        case "holdings": HoldingsView()
        case "water": WaterView()
        case "memo": MemoListView()
        case "image": ImageProcessView()
        case "dice": DiceView()
        default: EmptyView()
        }
    }
}

private struct ToolItem: Identifiable {
    let key: String
    let name: String
    let desc: String
    let icon: String
    let color: Color

    var id: String { key }
}

private struct ToolRow: View {
    let tool: ToolItem

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: tool.icon)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(tool.color)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                Text(tool.name)
                    .font(.headline)
                Text(tool.desc)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}
