import Foundation

public enum PlanningError: LocalizedError, Equatable, Sendable {
    case invalidPlan, invalidAccount, invalidAmount, insufficientHolding, invalidChronology
    case insufficientAllocation, unknownRecord, futureOccurrence, invalidOccurrence, stalePlan
    case inconsistentHistory

    public var errorDescription: String? {
        switch self {
        case .invalidPlan: "Enter complete, valid planning details."
        case .invalidAccount: "Choose accounts that match this activity and use the book currency."
        case .invalidAmount: "Enter a valid amount in the book currency."
        case .insufficientHolding: "There are not enough shares or outstanding principal for this activity."
        case .invalidChronology: "Record activity in effective-date order for this workflow."
        case .insufficientAllocation: "The cash account does not have enough unallocated funds."
        case .unknownRecord: "This plan or position is unavailable."
        case .futureOccurrence: "A scheduled transaction can post on or after its due date."
        case .invalidOccurrence: "This date does not belong to the recurring template."
        case .stalePlan: "The ledger changed. Refresh before trying again."
        case .inconsistentHistory: "The specialized records do not reconcile to the journal."
        }
    }
}
