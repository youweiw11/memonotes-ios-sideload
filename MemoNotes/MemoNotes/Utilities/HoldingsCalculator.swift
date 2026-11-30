import Foundation

struct HoldingSummary: Identifiable {
    var id: String { symbol }

    let symbol: String
    let name: String
    let qty: Int
    let costPrice: Double
    let priceNow: Double
    let marketValue: Double
    let totalCost: Double
    let pnl: Double
    let pnlPercent: Double
    let dayPnl: Double
    let feeRate: Double
    let status: String
    let hasQuote: Bool
    let flows: [HoldingRecord]

    var statusText: String {
        switch status {
        case "holding": return "持仓中"
        case "closed": return "已清仓"
        default: return "数据异常"
        }
    }
}

enum HoldingsCalculator {
    static func summarize(records: [HoldingRecord], quotes: [Quote]) -> [HoldingSummary] {
        let quoteMap = Dictionary(uniqueKeysWithValues: quotes.map { ($0.symbol, $0) })
        let groups = Dictionary(grouping: records) { $0.symbol.uppercased() }

        return groups.keys.sorted().compactMap { symbol in
            guard let flows = groups[symbol] else { return nil }
            var qty = 0
            var buyAmount = 0.0
            var sellAmount = 0.0
            var displayName = ""

            for flow in flows {
                let amount = flow.price * Double(flow.shares)
                if flow.action == "buy" {
                    qty += flow.shares
                    buyAmount += amount
                } else {
                    qty -= flow.shares
                    sellAmount += amount
                }
                if !flow.name.isEmpty { displayName = flow.name }
            }

            // 用户填写的名称优先；行情名称只作为兜底，且乱码（含 U+FFFD）一律不采用。
            let quote = quoteMap[symbol]
            if displayName.isEmpty,
               let quoteName = quote?.name,
               !quoteName.isEmpty,
               !quoteName.contains("\u{FFFD}") {
                displayName = quoteName
            }
            let feeRate = quote?.feeRate ?? 0
            let fee = min(max(feeRate, 0), 99.999) / 100
            let totalCost = buyAmount * (1 + fee) - sellAmount * (1 - fee)
            let status = qty < 0 ? "abnormal" : (qty == 0 ? "closed" : "holding")
            let priceNow = quote?.priceNow ?? 0
            let prevClose = quote?.prevClose ?? 0

            var costPrice = 0.0
            var marketValue = 0.0
            var pnl = 0.0
            var pnlPercent = 0.0
            var dayPnl = 0.0

            if status == "holding" && qty > 0 {
                costPrice = totalCost / Double(qty)
                marketValue = priceNow * Double(qty)
                pnl = marketValue - totalCost
                pnlPercent = totalCost == 0 ? 0 : pnl / abs(totalCost) * 100
                dayPnl = (priceNow - prevClose) * Double(qty)
            } else if status == "closed" {
                pnl = sellAmount * (1 - fee) - buyAmount * (1 + fee)
            }

            return HoldingSummary(
                symbol: symbol,
                name: displayName.isEmpty ? symbol : displayName,
                qty: qty,
                costPrice: costPrice,
                priceNow: priceNow,
                marketValue: marketValue,
                totalCost: totalCost,
                pnl: pnl,
                pnlPercent: pnlPercent,
                dayPnl: dayPnl,
                feeRate: feeRate,
                status: status,
                hasQuote: quote != nil,
                flows: flows.sorted { $0.date > $1.date }
            )
        }
    }

    static func money(_ value: Double) -> String {
        String(format: "%.2f", value)
    }

    static func signedMoney(_ value: Double) -> String {
        String(format: "%@%.2f", value >= 0 ? "+" : "", value)
    }

    static func percent(_ value: Double) -> String {
        String(format: "%@%.2f%%", value >= 0 ? "+" : "", value)
    }
}
