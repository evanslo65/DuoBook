import FinancialCore
import Foundation

public enum FXError: LocalizedError, Equatable, Sendable {
    case invalidAccounts, invalidAmount, unsupportedPair, missingRate, conversionMismatch
    case insufficientPosition(AccountID)
    case zeroCarryingAmount
    case requiresFXCorrection
    case invalidIdentity
    case staleReview

    public var errorDescription: String? {
        switch self {
        case .invalidAccounts: "Choose accounts that match the foreign currency and transaction type."
        case .invalidAmount: "Enter a positive amount in the required currency."
        case .unsupportedPair: "Offline exchange supports USD and TWD."
        case .missingRate: "Enter a positive foreign-to-book exchange rate."
        case .conversionMismatch: "The actual book amount must match the rounded result of the entered rate. Enter any fee separately."
        case .insufficientPosition: "There is not enough foreign cash or outstanding principal on the transaction date."
        case .zeroCarryingAmount: "The carrying amount rounds to zero. Use a larger foreign amount."
        case .requiresFXCorrection: "Use a foreign-currency correction for this transaction."
        case .invalidIdentity: "The foreign transaction has invalid or repeated identifiers."
        case .staleReview: "The ledger changed. Review the historical correction again."
        }
    }
}
