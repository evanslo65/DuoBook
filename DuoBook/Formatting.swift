import SwiftUI

extension Decimal {
    func currencyText(code: String = CurrencyCode.baseCode) -> String {
        let number = self as NSDecimalNumber
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.maximumFractionDigits = CurrencyCode.minorUnitScale(for: code)
        formatter.minimumFractionDigits = CurrencyCode.minorUnitScale(for: code)
        return formatter.string(from: number) ?? "\(code) \(number)"
    }

    static func minorUnits(_ minorUnits: Int64, currencyCode: String) -> Decimal {
        let scale = CurrencyCode.minorUnitScale(for: currencyCode)
        guard scale > 0 else { return Decimal(minorUnits) }
        return Decimal(minorUnits) / Decimal(Self.multiplier(forScale: scale))
    }

    func minorUnits(currencyCode: String) -> Int64 {
        let scale = CurrencyCode.minorUnitScale(for: currencyCode)
        let multiplier = Decimal(Self.multiplier(forScale: scale))
        let scaled = self * multiplier
        let number = NSDecimalNumber(decimal: scaled)
        return number.rounding(accordingToBehavior: Self.minorUnitRounding).int64Value
    }

    private static func multiplier(forScale scale: Int) -> Int64 {
        Int64(pow(10.0, Double(scale)))
    }

    private static let minorUnitRounding = NSDecimalNumberHandler(
        roundingMode: .plain,
        scale: 0,
        raiseOnExactness: false,
        raiseOnOverflow: false,
        raiseOnUnderflow: false,
        raiseOnDivideByZero: false
    )
}

extension Int64 {
    func currencyText(code: String) -> String {
        Decimal.minorUnits(self, currencyCode: code).currencyText(code: code)
    }
}

extension Color {
    static func accountColor(_ name: String) -> Color {
        switch name {
        case "blue": return .blue
        case "teal": return .teal
        case "green": return .green
        case "orange": return .orange
        case "purple": return .purple
        case "red": return .red
        case "indigo": return .indigo
        default: return .secondary
        }
    }
}
