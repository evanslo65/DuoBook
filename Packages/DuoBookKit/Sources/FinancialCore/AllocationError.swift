public enum AllocationError: Error, Equatable, Sendable {
    case negativeAmount
    case zeroTotalWeight
    case weightOverflow
}
