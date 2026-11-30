import SwiftUI

struct WaterView: View {
    @EnvironmentObject private var store: WaterStore
    @AppStorage("workbuddy-water-target") private var target: Int = 2000

    @State private var customAmount = ""
    @State private var showTarget = false
    @State private var targetInput = ""
    @State private var targetError = ""

    private let quickAmounts = [200, 300, 500]

    private var todayRecords: [WaterRecord] {
        let today = DateHelpers.todayString()
        return store.records.filter { $0.date == today }
    }

    private var todayTotal: Int {
        todayRecords.reduce(0) { $0 + $1.amount }
    }

    private var progress: Double {
        guard target > 0 else { return 0 }
        return min(Double(todayTotal) / Double(target) * 100, 100)
    }

    private var recentDailyStats: [WaterDayStat] {
        let calendar = Calendar.current
        let today = Date()
        var result: [WaterDayStat] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let key = DateHelpers.todayString(day)
            let items = store.records.filter { $0.date == key }
            let total = items.reduce(0) { $0 + $1.amount }
            result.append(WaterDayStat(date: key, total: total, count: items.count))
        }
        return result
    }

    private var groups: [WaterGroup] {
        let grouped = Dictionary(grouping: store.records) { $0.date }
        return grouped.keys.sorted(by: >).map { date in
            let items = grouped[date] ?? []
            return WaterGroup(date: date, items: items.sorted { $0.createdAt > $1.createdAt })
        }
    }

    var body: some View {
        List {
            Section("今日饮水") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(todayTotal)")
                            .font(.system(size: 40, weight: .bold))
                        Text("ml")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            targetInput = String(target)
                            targetError = ""
                            showTarget = true
                        } label: {
                            Label("目标 \(target) ml", systemImage: "target")
                                .font(.caption)
                        }
                        .buttonStyle(.bordered)
                    }

                    ProgressView(value: progress, total: 100)
                        .tint(.cyan)

                    HStack {
                        Text(todayTotal >= target ? "今日目标已达成" : "还差 \(max(target - todayTotal, 0)) ml")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(todayRecords.count) 次")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("快捷添加") {
                HStack(spacing: 10) {
                    ForEach(quickAmounts, id: \.self) { amount in
                        Button {
                            store.add(amount: amount, date: DateHelpers.todayString())
                        } label: {
                            Text("\(amount) ml")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                    }
                }
                HStack {
                    TextField("自定义 ml", text: $customAmount)
                        .keyboardType(.numberPad)
                    Button("添加") {
                        if let amount = Int(customAmount), amount > 0 {
                            store.add(amount: amount, date: DateHelpers.todayString())
                            customAmount = ""
                        }
                    }
                }
            }

            Section("每日饮水量（近 7 天）") {
                ForEach(recentDailyStats) { day in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(DateHelpers.dateLabel(day.date))
                                .font(.subheadline.weight(day.date == DateHelpers.todayString() ? .semibold : .regular))
                            Spacer()
                            Text("\(day.total) ml")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(day.total >= target ? .cyan : .primary)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Color.cyan.opacity(0.12))
                                Rectangle()
                                    .fill(Color.cyan)
                                    .frame(width: geo.size.width * CGFloat(min(Double(day.total) / Double(max(target, 1)), 1)))
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                        }
                        .frame(height: 6)
                    }
                    .padding(.vertical, 2)
                }
            }

            ForEach(groups) { group in
                Section(DateHelpers.dateLabel(group.date)) {
                    HStack {
                        Text("合计 \(group.items.reduce(0) { $0 + $1.amount }) ml")
                        Spacer()
                        Text("\(group.items.count) 次")
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)

                    ForEach(group.items) { record in
                        HStack {
                            Image(systemName: "drop.fill")
                                .foregroundStyle(.cyan)
                            Text(DateHelpers.timeText(record.createdAt))
                                .foregroundStyle(.secondary)
                            Text("\(record.amount) ml")
                            Spacer()
                            if !record.note.isEmpty {
                                Text(record.note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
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

            if store.records.isEmpty {
                Section {
                    Text("还没有饮水记录，点上面的快捷按钮添加。")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("喝水吧")
        .sheet(isPresented: $showTarget) {
            NavigationStack {
                Form {
                    Section("每日目标") {
                        TextField("目标 ml", text: $targetInput)
                            .keyboardType(.numberPad)
                        if !targetError.isEmpty {
                            Text(targetError)
                                .foregroundStyle(.red)
                                .font(.caption)
                        }
                    }
                }
                .navigationTitle("设置目标")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { showTarget = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            if let value = Int(targetInput), value > 0 {
                                target = value
                                showTarget = false
                            } else {
                                targetError = "请输入大于 0 的整数"
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct WaterDayStat: Identifiable {
    let date: String
    let total: Int
    let count: Int
    var id: String { date }
}

private struct WaterGroup: Identifiable {
    let date: String
    let items: [WaterRecord]
    var id: String { date }
}
