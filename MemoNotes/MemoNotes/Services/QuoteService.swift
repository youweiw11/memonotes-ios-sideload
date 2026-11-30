import Foundation

struct QuoteSnapshot {
    let symbol: String
    let name: String
    let price: Double
    let prevClose: Double
    let timeText: String
}

enum QuoteFetchError: LocalizedError {
    case invalidURL
    case badResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "行情地址无效"
        case .badResponse: return "行情服务返回异常"
        }
    }
}

enum QuoteService {
    /// 0 开头的指数属于上交所，不能当作深市股票处理。
    private static let shIndexCodes: Set<String> = ["000001", "000300", "000016", "000905", "000852"]

    static func tencentCode(for symbol: String) -> String {
        let code = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if code.count == 5 && code.allSatisfy({ $0.isNumber }) {
            return "hk" + code
        }
        if shIndexCodes.contains(code) {
            return "sh" + code
        }
        if let first = code.first, first == "5" || first == "6" || first == "9" {
            return "sh" + code
        }
        return "sz" + code
    }

    static func fetch(symbols: [String]) async throws -> [QuoteSnapshot] {
        let unique = Array(Set(symbols.map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        })).filter { !$0.isEmpty }.sorted()
        guard !unique.isEmpty else { return [] }

        let codes = unique.map { tencentCode(for: $0) }
        guard let url = URL(string: "https://qt.gtimg.cn/q=" + codes.joined(separator: ",")) else {
            throw QuoteFetchError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw QuoteFetchError.badResponse
        }

        let text = decodeTencentText(data)
        return parse(text: text, symbols: unique)
    }

    /// 腾讯行情返回 GBK/GB18030 文本。按候选编码严格解码；
    /// 不使用宽松 UTF-8 回退——否则中文会被解成乱码并覆盖用户填写的名称。
    private static func decodeTencentText(_ data: Data) -> String {
        let gb18030 = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        )
        let gbk95 = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GBK_95.rawValue)
        )
        let candidates: [String.Encoding] = [
            String.Encoding(rawValue: gb18030),
            String.Encoding(rawValue: gbk95),
            .utf8
        ]
        for encoding in candidates {
            if let text = String(data: data, encoding: encoding), !text.contains("\u{FFFD}") {
                return text
            }
        }
        return ""
    }

    private static func parse(text: String, symbols: [String]) -> [QuoteSnapshot] {
        var result: [QuoteSnapshot] = []
        for chunk in text.split(separator: ";") {
            let raw = String(chunk).trimmingCharacters(in: .whitespacesAndNewlines)
            guard raw.hasPrefix("v_"),
                  let equalIndex = raw.firstIndex(of: "="),
                  let firstQuote = raw.range(of: "\""),
                  let secondQuote = raw.range(of: "\"", range: firstQuote.upperBound..<raw.endIndex) else {
                continue
            }
            let keyStart = raw.index(raw.startIndex, offsetBy: 2)
            let key = String(raw[keyStart..<equalIndex])
            guard let symbol = symbols.first(where: { tencentCode(for: $0) == key }) else { continue }

            let body = String(raw[firstQuote.upperBound..<secondQuote.lowerBound])
            let fields = body.split(separator: "~", omittingEmptySubsequences: false).map(String.init)
            guard fields.count > 30 else { continue }

            let price = Double(fields[3]) ?? 0
            guard price > 0 else { continue }
            let prevClose = Double(fields[4]) ?? 0
            result.append(QuoteSnapshot(
                symbol: symbol,
                name: fields[1],
                price: price,
                prevClose: prevClose,
                timeText: fields[30]
            ))
        }
        return result
    }
}
