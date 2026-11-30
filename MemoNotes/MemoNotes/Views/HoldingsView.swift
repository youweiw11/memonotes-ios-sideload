import SwiftUI

struct HoldingsView: View {
    @EnvironmentObject private var store: HoldingsStore

    @State private var showTradeEditor = false
    @State private var editingRecord: HoldingRecord?
    @State private var presetSymbol = ""
    @State private var presetName = ""
    @State private var expandedSymbols: Set<String> = []

    @State private var isRefreshing = false
    @State private var refreshMessage = "尚未更新行情"
    @AppStorage("workbuddy-holdings-auto-refresh") private var autoRefresh = true
    @AppStorage("workbuddy-holdings-last-refresh") private var lastRefreshTime: Double = 0

    @State private var showQuoteEditor = false
    @State private var quoteSymbol = ""
    @State private var quoteName = ""
    @State private var quoteFeeRate = "0.05"
    @State private var quotePriceNow = ""
    @State private var quotePrevClose = ""
    @State private var quoteError = ""

    private let upColor = Color(red: 0.85, green: 0.16, blue: 0.18)
    private let downColor = Color(red: 0.00, green: 0.60, blue: 0.35)

    private var summaries: [HoldingSummary] {
        HoldingsCalculator.summarize(records: store.records, quotes: store.quotes)
    }

    var body: some View {
        List {
            Section("行情") {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(refreshMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let time = store.quotes.map(\.updatedAt).max() {
                            Text("行情时间 \(DateHelpers.timeText(time))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button {
                        Task { await refreshQuotes() }
                    } label: {
                        if isRefreshing {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isRefreshing)
                }
                Toggle("进入时自动更新股价", isOn: $autoRefresh)
                    .font(.caption)
                Text("自动更新会覆盖现价与昨收，费率设置保持不变。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if summaries.isEmpty {
                Section {
                    Text("还没有持仓流水，点右上角记一笔。")
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(summaries) { item in
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.headline)
                                Text(item.symbol)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(item.statusText)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(item.status == "holding" ? Color.blue.opacity(0.12) : Color.gray.opacity(0.12))
                                .clipShape(Capsule())
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            MetricCell(title: "持仓数量", value: "\(item.qty)")
                            MetricCell(title: "成本价", value: HoldingsCalculator.money(item.costPrice))
                            MetricCell(title: "当前股价", value: item.hasQuote ? HoldingsCalculator.money(item.priceNow) : "未设置")
                            MetricCell(title: "当前市值", value: HoldingsCalculator.money(item.marketValue))
                        }

                        Divider()

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            MetricCell(title: "持仓成本", value: HoldingsCalculator.money(item.totalCost))
                            MetricCell(
                                title: item.status == "closed" ? "已实现盈亏" : "浮动盈亏",
                                value: HoldingsCalculator.signedMoney(item.pnl),
                                color: pnlColor(item.pnl)
                            )
                            MetricCell(
                                title: "收益率",
                                value: item.status == "closed" ? "—" : HoldingsCalculator.percent(item.pnlPercent),
                                color: item.status == "closed" ? .primary : pnlColor(item.pnlPercent)
                            )
                            MetricCell(
                                title: "当日盈亏",
                                value: item.status == "holding" ? HoldingsCalculator.signedMoney(item.dayPnl) : "—",
                                color: item.status == "holding" ? pnlColor(item.dayPnl) : .primary
                            )
                        }

                        if item.status == "abnormal" {
                            Text("卖出数量超过持仓，请检查流水。")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }

                        HStack(spacing: 8) {
                            Button {
                                if expandedSymbols.contains(item.symbol) {
                                    expandedSymbols.remove(item.symbol)
                                } else {
                                    expandedSymbols.insert(item.symbol)
                                }
                            } label: {
                                Label(expandedSymbols.contains(item.symbol) ? "收起流水" : "查看流水", systemImage: "list.bullet")
                            }
                            .buttonStyle(.bordered)

                            Button {
                                openTrade(symbol: item.symbol, name: item.name)
                            } label: {
                                Label("记交易", systemImage: "plus")
                            }
                            .buttonStyle(.bordered)

                            Button {
                                openQuote(symbol: item.symbol, name: item.name)
                            } label: {
                                Label("行情费率", systemImage: "percent")
                            }
                            .buttonStyle(.bordered)
                        }

                    }
                    .padding(.vertical, 4)

                    // 流水作为 Section 内独立的列表行，避免左滑时多个删除按钮叠加显示。
                    if expandedSymbols.contains(item.symbol) {
                        ForEach(item.flows) { flow in
                            HStack {
                                Image(systemName: flow.action == "buy" ? "arrow.down.left" : "arrow.up.right")
                                    .foregroundStyle(flow.action == "buy" ? upColor : downColor)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(flow.action == "buy" ? "买入" : "卖出") \(flow.shares) 股 @ \(HoldingsCalculator.money(flow.price))")
                                        .font(.subheadline)
                                    Text("\(flow.date)\(flow.note.isEmpty ? "" : " · \(flow.note)")")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    editingRecord = flow
                                    presetSymbol = ""
                                    presetName = ""
                                    showTradeEditor = true
                                } label: {
                                    Image(systemName: "pencil")
                                }
                                .buttonStyle(.borderless)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    store.delete(record: flow)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("资本分析")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await refreshQuotes() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(isRefreshing)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    openTrade(symbol: "", name: "")
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showTradeEditor, onDismiss: { editingRecord = nil }) {
            NavigationStack {
                TradeEditorView(
                    record: editingRecord,
                    presetSymbol: presetSymbol,
                    presetName: presetName,
                    onSave: { store.save(record: $0) }
                )
            }
        }
        .sheet(isPresented: $showQuoteEditor) {
            NavigationStack {
                QuoteEditorView(
                    symbol: quoteSymbol,
                    name: quoteName,
                    feeRate: quoteFeeRate,
                    priceNow: quotePriceNow,
                    prevClose: quotePrevClose,
                    existing: store.quote(for: quoteSymbol),
                    onSave: { quote in store.save(quote: quote) }
                )
            }
        }
        .alert("输入有误", isPresented: Binding(
            get: { !quoteError.isEmpty },
            set: { if !$0 { quoteError = "" } }
        )) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(quoteError)
        }
        .task {
            if autoRefresh {
                await refreshQuotes(automatic: true)
            }
        }
    }

    private func refreshQuotes(automatic: Bool = false) async {
        let symbols = await MainActor.run {
            Array(Set(store.records.map { $0.symbol.uppercased() })).sorted()
        }
        guard !symbols.isEmpty else { return }

        if automatic {
            let now = Date().timeIntervalSince1970
            if now - lastRefreshTime < 120 { return }
        }

        await MainActor.run { isRefreshing = true }
        do {
            let snapshots = try await QuoteService.fetch(symbols: symbols)
            await MainActor.run {
                store.applyQuotes(snapshots)
                isRefreshing = false
                lastRefreshTime = Date().timeIntervalSince1970
                if snapshots.isEmpty {
                    refreshMessage = "未获取到行情，请稍后重试"
                } else {
                    refreshMessage = "已更新 \(snapshots.count) 个标的 · \(DateHelpers.timeText(Date()))"
                }
            }
        } catch {
            await MainActor.run {
                isRefreshing = false
                refreshMessage = "行情更新失败：\(error.localizedDescription)"
            }
        }
    }

    private func openTrade(symbol: String, name: String) {
        editingRecord = nil
        presetSymbol = symbol
        presetName = name
        showTradeEditor = true
    }

    private func openQuote(symbol: String, name: String) {
        let existing = store.quote(for: symbol)
        let stored = existing?.name ?? ""
        quoteSymbol = symbol
        // 乱码名称（含 U+FFFD）不再展示，回退到流水里用户填写的名称。
        quoteName = (!stored.isEmpty && !stored.contains("\u{FFFD}")) ? stored : name
        quoteFeeRate = existing.map { HoldingsCalculator.money($0.feeRate) } ?? "0.05"
        // 现价/昨收留空表示沿用已有行情；这样只改费率也不会把价格清零。
        quotePriceNow = existing
            .map { $0.priceNow > 0 ? HoldingsCalculator.money($0.priceNow) : "" } ?? ""
        quotePrevClose = existing
            .map { $0.prevClose > 0 ? HoldingsCalculator.money($0.prevClose) : "" } ?? ""
        showQuoteEditor = true
    }

    private func pnlColor(_ value: Double) -> Color {
        if value > 0 { return upColor }
        if value < 0 { return downColor }
        return .primary
    }
}

private struct MetricCell: View {
    let title: String
    let value: String
    var color: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(color)
        }
    }
}

private struct TradeEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let record: HoldingRecord?
    let presetSymbol: String
    let presetName: String
    let onSave: (HoldingRecord) -> Void

    @State private var symbol: String
    @State private var name: String
    @State private var action: String
    @State private var price: String
    @State private var shares: String
    @State private var date: String
    @State private var note: String
    @State private var error: String?

    init(record: HoldingRecord?, presetSymbol: String, presetName: String, onSave: @escaping (HoldingRecord) -> Void) {
        self.record = record
        self.presetSymbol = presetSymbol
        self.presetName = presetName
        self.onSave = onSave
        _symbol = State(initialValue: record?.symbol ?? presetSymbol)
        _name = State(initialValue: record?.name ?? presetName)
        _action = State(initialValue: record?.action ?? "buy")
        _price = State(initialValue: record.map { HoldingsCalculator.money($0.price) } ?? "")
        _shares = State(initialValue: record.map { String($0.shares) } ?? "")
        _date = State(initialValue: record?.date ?? DateHelpers.todayString())
        _note = State(initialValue: record?.note ?? "")
    }

    var body: some View {
        Form {
            Section("标的") {
                TextField("代码，如 159307", text: $symbol)
                    .autocapitalization(.allCharacters)
                TextField("名称（可选）", text: $name)
                Picker("操作", selection: $action) {
                    Text("买入").tag("buy")
                    Text("卖出").tag("sell")
                }
                .pickerStyle(.segmented)
            }

            Section("交易") {
                TextField("成交价", text: $price)
                    .keyboardType(.decimalPad)
                TextField("股数", text: $shares)
                    .keyboardType(.numberPad)
                TextField("日期 YYYY-MM-DD", text: $date)
                TextField("备注（可选）", text: $note)
            }
        }
        .navigationTitle(record == nil ? "记一笔交易" : "编辑交易")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") { save() }
            }
        }
        .alert("输入有误", isPresented: Binding(
            get: { error != nil },
            set: { if !$0 { error = nil } }
        )) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(error ?? "")
        }
    }

    private func save() {
        let trimmed = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !trimmed.isEmpty, trimmed.count <= 12, trimmed.range(of: "^[0-9A-Z]+$", options: .regularExpression) != nil else {
            error = "代码只能包含数字和大写字母，且不超过 12 位"
            return
        }
        guard let priceValue = Double(price), priceValue > 0 else {
            error = "成交价必须大于 0"
            return
        }
        guard let shareValue = Int(shares), shareValue > 0 else {
            error = "股数必须是正整数"
            return
        }
        guard DateHelpers.date(from: date) != nil else {
            error = "日期格式应为 YYYY-MM-DD"
            return
        }

        let now = Date()
        let item = HoldingRecord(
            id: record?.id ?? UUID(),
            symbol: trimmed,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            action: action,
            price: (priceValue * 1000).rounded() / 1000,
            shares: shareValue,
            date: date,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: record?.createdAt ?? now,
            updatedAt: now
        )
        onSave(item)
        dismiss()
    }
}

private struct QuoteEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let symbol: String
    let name: String
    let feeRate: String
    let priceNow: String
    let prevClose: String
    let existing: Quote?
    let onSave: (Quote) -> Void

    @State private var feeRateText: String
    @State private var priceNowText: String
    @State private var prevCloseText: String
    @State private var error = ""

    init(
        symbol: String,
        name: String,
        feeRate: String,
        priceNow: String,
        prevClose: String,
        existing: Quote?,
        onSave: @escaping (Quote) -> Void
    ) {
        self.symbol = symbol
        self.name = name
        self.feeRate = feeRate
        self.priceNow = priceNow
        self.prevClose = prevClose
        self.existing = existing
        self.onSave = onSave
        _feeRateText = State(initialValue: feeRate)
        _priceNowText = State(initialValue: priceNow)
        _prevCloseText = State(initialValue: prevClose)
    }

    var body: some View {
        Form {
            Section {
                Text(symbol)
                    .font(.headline)
                if !name.isEmpty {
                    Text(name).foregroundStyle(.secondary)
                }
            }
            Section("行情与费率") {
                TextField("费率 %", text: $feeRateText)
                    .keyboardType(.decimalPad)
                TextField("现价（留空保留原有价格）", text: $priceNowText)
                    .keyboardType(.decimalPad)
                TextField("昨收（留空保留原有价格）", text: $prevCloseText)
                    .keyboardType(.decimalPad)
            }
            Section {
                Text("可只填写费率保存。现价/昨收留空则沿用已有行情价格，不会被清零；自动更新也不会覆盖费率。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("行情费率")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") { save() }
            }
        }
        .alert("输入有误", isPresented: Binding(
            get: { !error.isEmpty },
            set: { if !$0 { error = "" } }
        )) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(error)
        }
    }

    private func save() {
        guard let fee = Double(feeRateText), fee >= 0, fee < 100 else {
            error = "费率需在 0 到 100 之间"
            return
        }
        // 现价/昨收留空表示沿用已有行情，不覆盖、不清零。
        let nowPrice: Double
        if priceNowText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            nowPrice = existing?.priceNow ?? 0
        } else {
            guard let value = Double(priceNowText), value >= 0 else {
                error = "现价需为不小于 0 的数字，或留空保留原值"
                return
            }
            nowPrice = value
        }
        let prev: Double
        if prevCloseText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            prev = existing?.prevClose ?? 0
        } else {
            guard let value = Double(prevCloseText), value >= 0 else {
                error = "昨收需为不小于 0 的数字，或留空保留原值"
                return
            }
            prev = value
        }

        onSave(Quote(
            symbol: symbol,
            name: name,
            feeRate: fee,
            priceNow: nowPrice,
            prevClose: prev
        ))
        dismiss()
    }
}
