/// Supported denominations. Storage precision is independent of display preferences.
public enum Currency: String, CaseIterable, Codable, Sendable {
    case usd = "USD"
    case twd = "TWD"
    case jpy = "JPY"
    case eur = "EUR"
    case gbp = "GBP"
    case kwd = "KWD"

    /// Retain the catalog version with persisted values if precision rules change.
    public static let catalogVersion = 1

    public var minorUnitExponent: Int {
        switch self {
        case .jpy: 0
        case .usd, .twd, .eur, .gbp: 2
        case .kwd: 3
        }
    }
}
