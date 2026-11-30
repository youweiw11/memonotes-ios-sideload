import Foundation

enum DateHelpers {
    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        return f
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let displayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M月d日"
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let weekdaySymbols = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    static func monthString(_ date: Date = Date()) -> String {
        monthFormatter.string(from: date)
    }

    static func todayString(_ date: Date = Date()) -> String {
        dayFormatter.string(from: date)
    }

    static func date(from string: String) -> Date? {
        dayFormatter.date(from: string)
    }

    static func shiftMonth(_ month: String, by delta: Int) -> String {
        guard let date = monthFormatter.date(from: month) else { return month }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        guard let shifted = calendar.date(byAdding: .month, value: delta, to: date) else { return month }
        return monthFormatter.string(from: shifted)
    }

    static func monthLabel(_ month: String) -> String {
        guard let date = monthFormatter.date(from: month) else { return month }
        let parts = month.split(separator: "-")
        if parts.count == 2 {
            return "\(parts[0])年\(Int(parts[1]) ?? 1)月"
        }
        return monthFormatter.string(from: date)
    }

    static func formatDateLabel(_ string: String) -> String {
        guard let date = date(from: string) else { return string }
        let weekday = Calendar.current.component(.weekday, from: date) - 1
        let index = max(0, min(weekdaySymbols.count - 1, weekday))
        return "\(displayFormatter.string(from: date)) · \(weekdaySymbols[index])"
    }

    static func dateLabel(_ string: String) -> String {
        if string == todayString() { return "今天" }
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        if string == todayString(yesterday) { return "昨天" }
        guard let date = date(from: string) else { return string }
        return displayFormatter.string(from: date)
    }

    static func timeText(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }
}
