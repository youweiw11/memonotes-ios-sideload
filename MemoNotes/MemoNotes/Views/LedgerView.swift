import SwiftUI
import PhotosUI

struct LedgerView: View {
    @EnvironmentObject private var store: LedgerStore

    @State private var activeMonth = DateHelpers.monthString()
    @State private var showEditor = false
    @State private var editingRecord: LedgerRecord?

    private let expenseCategories = ["餐饮", "交通", "购物", "居住", "娱乐", "医疗", "教育", "人情", "其他"]
    private let incomeCategories = ["工资", "奖金", "理财", "兼职", "其他"]

    private var monthRecords: [LedgerRecord] {
        store.records.filter { $0.date.hasPrefix(activeMonth) }
    }

    private var income: Double {
        monthRecords.filter { $0.type == "income" }.reduce(0) { $0 + $1.amount }
    }

    private var expense: Double {
        monthRecords.filter { $0.type == "expense" }.reduce(0) { $0 + $1.amount }
    }

    private var groups: [LedgerGroup] {
        let grouped = Dictionary(grouping: monthRecords) { $0.date }
        return grouped.keys.sorted(by: >).map { date in
            let items = grouped[date] ?? []
            return LedgerGroup(
                date: date,
                items: items.sorted { $0.updatedAt > $1.updatedAt },
                income: items.filter { $0.type == "income" }.reduce(0) { $0 + $1.amount },
                expense: items.filter { $0.type == "expense" }.reduce(0) { $0 + $1.amount }
            )
        }
    }

    private var breakdown: [CategoryBreakdown] {
        let expenses = monthRecords.filter { $0.type == "expense" }
        let grouped = Dictionary(grouping: expenses) { $0.category }
        let total = expenses.reduce(0) { $0 + $1.amount }
        return grouped.map { category, items in
            let amount = items.reduce(0) { $0 + $1.amount }
            return CategoryBreakdown(
                category: category,
                amount: amount,
                percent: total == 0 ? 0 : amount / total * 100
            )
        }.sorted { $0.amount > $1.amount }
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Button { activeMonth = DateHelpers.shiftMonth(activeMonth, by: -1) } label: {
                        Image(systemName: "chevron.left")
                    }
                    Spacer()
                    Text(DateHelpers.monthLabel(activeMonth))
                        .font(.headline)
                    Spacer()
                    Button {
                        if activeMonth < DateHelpers.monthString() {
                            activeMonth = DateHelpers.shiftMonth(activeMonth, by: 1)
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(activeMonth >= DateHelpers.monthString())
                }
            }

            Section("本月概览") {
                HStack {
                    Metric(title: "收入", value: HoldingsCalculator.money(income), color: .orange)
                    Metric(title: "支出", value: HoldingsCalculator.money(expense), color: .green)
                    Metric(title: "结余", value: HoldingsCalculator.money(income - expense), color: .primary)
                }
            }

            if !breakdown.isEmpty {
                Section("支出构成") {
                    ForEach(breakdown) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(item.category)
                                Spacer()
                                Text("\(HoldingsCalculator.money(item.amount)) · \(Int(item.percent))%")
                                    .foregroundStyle(.secondary)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Rectangle().fill(Color.gray.opacity(0.12))
                                    Rectangle()
                                        .fill(Color.blue.opacity(0.75))
                                        .frame(width: geo.size.width * CGFloat(min(max(item.percent, 0), 100)) / 100)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                            .frame(height: 8)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }

            ForEach(groups) { group in
                Section(DateHelpers.formatDateLabel(group.date)) {
                    HStack {
                        Text("支出 \(HoldingsCalculator.money(group.expense))")
                        Spacer()
                        Text("收入 \(HoldingsCalculator.money(group.income))")
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)

                    ForEach(group.items) { record in
                        NavigationLink(value: record) {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: record.type == "income" ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                                    .foregroundStyle(record.type == "income" ? .orange : .green)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(record.category)
                                        .font(.headline)
                                    if !record.note.isEmpty {
                                        Text(record.note)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    if !record.imagePaths.isEmpty {
                                        HStack(spacing: 4) {
                                            ForEach(record.imagePaths.prefix(3), id: \.self) { path in
                                                if let image = ImageFileStore.image(for: path) {
                                                    Image(uiImage: image)
                                                        .resizable()
                                                        .scaledToFill()
                                                        .frame(width: 32, height: 32)
                                                        .clipShape(RoundedRectangle(cornerRadius: 5))
                                                }
                                            }
                                        }
                                    }
                                }
                                Spacer()
                                Text("\(record.type == "income" ? "+" : "-")\(HoldingsCalculator.money(record.amount))")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(record.type == "income" ? .orange : .green)
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                store.delete(record)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            }

            if monthRecords.isEmpty {
                Section {
                    Text("本月还没有账目，点右上角添加。")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("记账本")
        .navigationDestination(for: LedgerRecord.self) { record in
            LedgerDetailView(
                record: record,
                expenseCategories: expenseCategories,
                incomeCategories: incomeCategories,
                onSave: { updated in
                    store.save(updated)
                    activeMonth = String(updated.date.prefix(7))
                }
            )
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    editingRecord = nil
                    showEditor = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showEditor, onDismiss: { editingRecord = nil }) {
            NavigationStack {
                LedgerEditorView(
                    record: editingRecord,
                    expenseCategories: expenseCategories,
                    incomeCategories: incomeCategories,
                    onSave: { record in
                        store.save(record)
                        activeMonth = String(record.date.prefix(7))
                    }
                )
            }
        }
    }
}

private struct LedgerGroup: Identifiable {
    let date: String
    let items: [LedgerRecord]
    let income: Double
    let expense: Double
    var id: String { date }
}

private struct CategoryBreakdown: Identifiable {
    let category: String
    let amount: Double
    let percent: Double
    var id: String { category }
}

private struct Metric: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 查看模式（只读详情）

private struct LedgerDetailView: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let record: LedgerRecord
    let expenseCategories: [String]
    let incomeCategories: [String]
    let onSave: (LedgerRecord) -> Void

    @State private var showEditor = false
    @State private var showDeleteConfirm = false
    @State private var viewerPaths: [String]?
    @State private var viewerIndex = 0

    /// 从 store 读取最新记录，编辑保存后详情会自动刷新。
    private var current: LedgerRecord {
        store.records.first { $0.id == record.id } ?? record
    }

    var body: some View {
        List {
            Section {
                HStack(alignment: .firstTextBaseline) {
                    Label(current.type == "income" ? "收入" : "支出",
                          systemImage: current.type == "income" ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                        .foregroundStyle(current.type == "income" ? .orange : .green)
                    Spacer()
                    Text("\(current.type == "income" ? "+" : "-")\(HoldingsCalculator.money(current.amount))")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(current.type == "income" ? .orange : .green)
                }
                DetailRow(title: "分类", value: current.category)
                DetailRow(title: "日期", value: current.date)
            }

            if !current.note.isEmpty {
                Section("备注") {
                    Text(current.note)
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
                                    viewerPaths = current.imagePaths
                                    viewerIndex = index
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
                        Text("删除账目")
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle("账目详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("编辑") { showEditor = true }
            }
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                LedgerEditorView(
                    record: current,
                    expenseCategories: expenseCategories,
                    incomeCategories: incomeCategories,
                    onSave: onSave
                )
            }
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { viewerPaths != nil },
                set: { if !$0 { viewerPaths = nil } }
            )
        ) {
            if let paths = viewerPaths {
                LedgerImageViewer(paths: paths, initialIndex: viewerIndex)
            }
        }
        .confirmationDialog("删除这条账目？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                let item = current
                ImageFileStore.removeAll(item.imagePaths)
                store.delete(item)
                dismiss()
            }
            Button("取消", role: .cancel) {}
        }
    }
}

private struct DetailRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value)
        }
    }
}

// MARK: - 图片放大查看器

private struct LedgerImageViewer: View {
    let paths: [String]
    let initialIndex: Int

    @Environment(\.dismiss) private var dismiss
    @State private var selection: Int
    @State private var showSaved = false

    init(paths: [String], initialIndex: Int) {
        self.paths = paths
        self.initialIndex = initialIndex
        _selection = State(initialValue: initialIndex)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TabView(selection: $selection) {
                ForEach(Array(paths.enumerated()), id: \.offset) { index, path in
                    ZoomableImageView(image: ImageFileStore.image(for: path))
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    Spacer()
                    Text("\(selection + 1) / \(paths.count)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    Spacer()
                    Button { saveCurrent() } label: {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                Spacer()

                Text("左右滑动切换 · 双指缩放")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.bottom, 20)
            }
        }
        .alert("已保存到相册", isPresented: $showSaved) {
            Button("好", role: .cancel) {}
        }
    }

    private func saveCurrent() {
        guard paths.indices.contains(selection),
              let image = ImageFileStore.image(for: paths[selection]) else { return }
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        showSaved = true
    }
}

private struct ZoomableImageView: View {
    let image: UIImage?

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                scale = min(max(lastScale * value, 1), 6)
                            }
                            .onEnded { _ in
                                lastScale = scale
                                if scale <= 1.01 {
                                    scale = 1
                                    lastScale = 1
                                    offset = .zero
                                    lastOffset = .zero
                                }
                            }
                    )
                    .simultaneousGesture(
                        DragGesture()
                            .onChanged { value in
                                guard scale > 1 else { return }
                                offset = CGSize(
                                    width: lastOffset.width + value.translation.width,
                                    height: lastOffset.height + value.translation.height
                                )
                            }
                            .onEnded { _ in lastOffset = offset }
                    )
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 编辑模式

private struct LedgerEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let record: LedgerRecord?
    let expenseCategories: [String]
    let incomeCategories: [String]
    let onSave: (LedgerRecord) -> Void

    @State private var type: String
    @State private var amountText: String
    @State private var category: String
    @State private var note: String
    @State private var date: String
    @State private var imagePaths: [String]
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var errorMessage: String?
    @State private var didSave = false

    private let originalPaths: [String]

    init(
        record: LedgerRecord?,
        expenseCategories: [String],
        incomeCategories: [String],
        onSave: @escaping (LedgerRecord) -> Void
    ) {
        self.record = record
        self.expenseCategories = expenseCategories
        self.incomeCategories = incomeCategories
        self.onSave = onSave
        self.originalPaths = record?.imagePaths ?? []
        _type = State(initialValue: record?.type ?? "expense")
        _amountText = State(initialValue: record.map { HoldingsCalculator.money($0.amount) } ?? "")
        _category = State(initialValue: record?.category ?? expenseCategories.first ?? "其他")
        _note = State(initialValue: record?.note ?? "")
        _date = State(initialValue: record?.date ?? DateHelpers.todayString())
        _imagePaths = State(initialValue: record?.imagePaths ?? [])
    }

    private var categories: [String] {
        type == "income" ? incomeCategories : expenseCategories
    }

    var body: some View {
        Form {
            Section("类型") {
                Picker("类型", selection: $type) {
                    Text("支出").tag("expense")
                    Text("收入").tag("income")
                }
                .pickerStyle(.segmented)
                .onChange(of: type) { newType in
                    let list = newType == "income" ? incomeCategories : expenseCategories
                    if !list.contains(category) { category = list.first ?? "其他" }
                }
            }

            Section("账目") {
                TextField("金额", text: $amountText)
                    .keyboardType(.decimalPad)
                Picker("分类", selection: $category) {
                    ForEach(categories, id: \.self) { Text($0).tag($0) }
                }
                TextField("日期 YYYY-MM-DD", text: $date)
                TextField("备注（可选）", text: $note)
            }

            Section("图片（最多 9 张）") {
                if !imagePaths.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(imagePaths, id: \.self) { path in
                                ZStack(alignment: .topTrailing) {
                                    if let image = ImageFileStore.image(for: path) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 60, height: 60)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    Button {
                                        imagePaths.removeAll { $0 == path }
                                        ImageFileStore.remove(path)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(.white)
                                    }
                                }
                            }
                        }
                    }
                }
                PhotosPicker(selection: $pickerItems, maxSelectionCount: 9, matching: .images) {
                    Label("添加图片", systemImage: "photo")
                }
                .disabled(imagePaths.count >= 9)
            }
        }
        .navigationTitle(record == nil ? "新建账目" : "编辑账目")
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
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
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
                        if imagePaths.count < 9 { imagePaths.append(name) } else { ImageFileStore.remove(name) }
                    }
                }
                await MainActor.run { pickerItems = [] }
            }
        }
        .onDisappear {
            guard !didSave else { return }
            ImageFileStore.removeAll(imagePaths.filter { !originalPaths.contains($0) })
        }
    }

    private func save() {
        guard let amount = Double(amountText), amount > 0 else {
            errorMessage = "请输入大于 0 的金额"
            return
        }
        guard DateHelpers.date(from: date) != nil else {
            errorMessage = "日期格式应为 YYYY-MM-DD"
            return
        }

        didSave = true
        ImageFileStore.removeAll(originalPaths.filter { !imagePaths.contains($0) })
        let now = Date()
        let item = LedgerRecord(
            id: record?.id ?? UUID(),
            type: type,
            amount: (amount * 100).rounded() / 100,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            date: date,
            imagePaths: imagePaths,
            createdAt: record?.createdAt ?? now,
            updatedAt: now
        )
        onSave(item)
        dismiss()
    }
}
