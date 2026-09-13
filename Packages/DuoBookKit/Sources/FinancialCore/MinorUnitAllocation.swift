public enum MinorUnitAllocation {
    /// Allocates a nonnegative minor-unit total, breaking equal remainders in input order.
    public static func allocate(_ minorUnits: Int64, weights: [UInt64]) throws -> [Int64] {
        guard minorUnits >= 0 else { throw AllocationError.negativeAmount }
        var totalWeight: UInt64 = 0
        for weight in weights {
            let (sum, overflow) = totalWeight.addingReportingOverflow(weight)
            guard !overflow else { throw AllocationError.weightOverflow }
            totalWeight = sum
        }
        guard totalWeight > 0 else { throw AllocationError.zeroTotalWeight }

        var shares: [Int64] = []
        var remainders: [UInt64] = []
        var residual = minorUnits
        for weight in weights {
            // A product can exceed UInt64 even though its quotient fits within minorUnits.
            let product = UInt64(minorUnits).multipliedFullWidth(by: weight)
            let (quotient, remainder) = totalWeight.dividingFullWidth(product)
            let share = Int64(quotient)
            shares.append(share)
            remainders.append(remainder)
            residual -= share
        }

        let priority = remainders.indices.sorted { left, right in
            if remainders[left] == remainders[right] { return left < right }
            return remainders[left] > remainders[right]
        }
        for index in priority.prefix(Int(residual)) {
            shares[index] += 1
        }
        return shares
    }
}
