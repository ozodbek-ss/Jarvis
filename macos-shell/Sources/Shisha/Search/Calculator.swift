import Foundation

/// Xavfsiz kalkulyator: + - * / ^ % va qavslar. NSExpression ishlatilmaydi
/// (u noto'g'ri ifodada ilovani yiqitishi mumkin).
enum Calculator {
    static func evaluate(_ raw: String) -> Double? {
        let text = raw
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty,
              text.contains(where: { "+-*/^%(".contains($0) }),
              text.allSatisfy({ "0123456789.+-*/^%()".contains($0) }) else { return nil }
        var parser = Parser(chars: Array(text))
        guard let value = parser.expression(), parser.index == parser.chars.count, value.isFinite else { return nil }
        return value
    }

    static func format(_ value: Double) -> String {
        if value == value.rounded() && abs(value) < 1e15 { return String(Int64(value)) }
        let f = NumberFormatter()
        f.maximumFractionDigits = 8
        f.minimumIntegerDigits = 1
        f.decimalSeparator = "."
        f.usesGroupingSeparator = false
        return f.string(from: NSNumber(value: value)) ?? String(value)
    }

    private struct Parser {
        let chars: [Character]
        var index = 0

        mutating func peek() -> Character? { index < chars.count ? chars[index] : nil }

        mutating func expression() -> Double? {
            guard var lhs = term() else { return nil }
            while let c = peek(), c == "+" || c == "-" {
                index += 1
                guard let rhs = term() else { return nil }
                lhs = c == "+" ? lhs + rhs : lhs - rhs
            }
            return lhs
        }

        mutating func term() -> Double? {
            guard var lhs = power() else { return nil }
            while let c = peek(), c == "*" || c == "/" || c == "%" {
                index += 1
                guard let rhs = power() else { return nil }
                switch c {
                case "*": lhs *= rhs
                case "/": lhs /= rhs
                default: lhs = lhs.truncatingRemainder(dividingBy: rhs)
                }
            }
            return lhs
        }

        mutating func power() -> Double? {
            guard let base = unary() else { return nil }
            if peek() == "^" {
                index += 1
                guard let exp = power() else { return nil }
                return pow(base, exp)
            }
            return base
        }

        mutating func unary() -> Double? {
            if peek() == "-" { index += 1; return unary().map { -$0 } }
            if peek() == "+" { index += 1; return unary() }
            return primary()
        }

        mutating func primary() -> Double? {
            if peek() == "(" {
                index += 1
                guard let v = expression(), peek() == ")" else { return nil }
                index += 1
                return v
            }
            let start = index
            while let c = peek(), c.isNumber || c == "." { index += 1 }
            guard index > start else { return nil }
            return Double(String(chars[start..<index]))
        }
    }
}
