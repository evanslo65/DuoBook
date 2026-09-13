import Foundation
import LedgerDomain
import Testing

struct AccountClassificationTests {
    @Test(arguments: [
        (AccountType.asset, PostingSide.debit, PostingSide.credit),
        (.liability, .credit, .debit),
        (.equity, .credit, .debit),
        (.income, .credit, .debit),
        (.expense, .debit, .credit),
    ])
    func normalAndContraSides(type: AccountType, normal: PostingSide, contra: PostingSide) {
        let standard = AccountClassification(type: type)
        #expect(standard.normalSide == normal)
        #expect(!standard.isContra)
        #expect(!AccountClassification(type: type, normalSide: normal).isContra)

        let reversed = AccountClassification(type: type, normalSide: contra)
        #expect(reversed.type == type)
        #expect(reversed.normalSide == contra)
        #expect(reversed.isContra)
    }

    @Test func postingSidesReverseInBothDirections() {
        #expect(PostingSide.debit.opposite == .credit)
        #expect(PostingSide.credit.opposite == .debit)
    }

    @Test func preservesAnExplicitContraSideWhenEncoded() throws {
        let original = AccountClassification(type: .asset, normalSide: .credit)
        let encoded = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(AccountClassification.self, from: encoded) == original)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(
                AccountClassification.self,
                from: Data(#"{"type":"asset","normalSide":"unknown"}"#.utf8)
            )
        }
    }
}
