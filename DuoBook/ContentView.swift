import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.name) private var accounts: [Account]
    @Query(sort: \LedgerTransaction.date, order: .reverse) private var transactions: [LedgerTransaction]
    @State private var showingExpenseSheet = false
    @State private var showingIncomeSheet = false
    @State private var showingTransferSheet = false
    @State private var showingAccountSheet = false

    private var snapshot: AccountingSnapshot {
        AccountingLedger.snapshot(accounts: accounts, transactions: transactions)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    EquationCard(snapshot: snapshot)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ActionButton(title: "Expense", systemImage: "minus.circle.fill", tint: .orange) {
                            showingExpenseSheet = true
                        }
                        ActionButton(title: "Income", systemImage: "plus.circle.fill", tint: .green) {
                            showingIncomeSheet = true
                        }
                        ActionButton(title: "Transfer", systemImage: "arrow.left.arrow.right.circle.fill", tint: .blue) {
                            showingTransferSheet = true
                        }
                    }

                    AccountSection()
                    TransactionSection()
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Ledger")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAccountSheet = true
                    } label: {
                        Label("Add Account", systemImage: "folder.badge.plus")
                    }
                }
            }
            .sheet(isPresented: $showingExpenseSheet) {
                ExpenseSheet()
            }
            .sheet(isPresented: $showingIncomeSheet) {
                IncomeSheet()
            }
            .sheet(isPresented: $showingTransferSheet) {
                TransferSheet()
            }
            .sheet(isPresented: $showingAccountSheet) {
                AddAccountSheet()
            }
            .task {
                AccountingLedger.seedSampleLedgerIfNeeded(accounts: accounts, in: modelContext)
            }
        }
    }
}

private struct EquationCard: View {
    let snapshot: AccountingSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(snapshot.isBalanced ? "Balanced" : "Out of balance", systemImage: snapshot.isBalanced ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(snapshot.isBalanced ? .green : .red)
                Spacer()
                Text("A = L + E")
                    .font(.subheadline.monospaced().weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                AmountBlock(title: "Assets", amount: snapshot.assets)
                Text("=")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.secondary)
                AmountBlock(title: "Liabilities + Equity", amount: snapshot.expandedRightSide)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Equity includes retained earnings: income minus expenses.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("Income \(snapshot.income.currencyText(code: snapshot.baseCurrencyCode)) - Expenses \(snapshot.expenses.currencyText(code: snapshot.baseCurrencyCode)) = \(snapshot.retainedEarnings.currencyText(code: snapshot.baseCurrencyCode))")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct AmountBlock: View {
    let title: String
    let amount: Decimal
    var currencyCode = CurrencyCode.baseCode

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(amount.currencyText(code: currencyCode))
                .font(.title3.monospacedDigit().weight(.semibold))
                .minimumScaleFactor(0.72)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ActionButton: View {
    let title: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .tint(tint)
    }
}

private struct AccountSection: View {
    @Query(sort: \Account.name) private var accounts: [Account]
    @Query(sort: \LedgerTransaction.date, order: .reverse) private var transactions: [LedgerTransaction]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accounts")
                .font(.title3.weight(.semibold))

            ForEach(AccountType.allCases) { type in
                let typedAccounts = accounts.filter { $0.type == type }
                if !typedAccounts.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(type.displayName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ForEach(typedAccounts) { account in
                            HStack {
                                Circle()
                                    .fill(Color.accountColor(account.colorName))
                                    .frame(width: 10, height: 10)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(account.name)
                                    Text(account.currencyCode)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(AccountingLedger.balance(for: account, transactions: transactions).currencyText(code: account.currencyCode))
                                    .font(.body.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .background(.background)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
            }
        }
    }
}

private struct TransactionSection: View {
    @Query(sort: \LedgerTransaction.date, order: .reverse) private var transactions: [LedgerTransaction]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Transactions")
                .font(.title3.weight(.semibold))

            ForEach(transactions) { transaction in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(transaction.memo)
                                .font(.headline)
                            Text(transaction.date, style: .date)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Label("Balanced", systemImage: "checkmark.circle.fill")
                            .labelStyle(.iconOnly)
                            .foregroundStyle(transaction.isBalanced ? .green : .red)
                    }

                    ForEach(transaction.entries) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.account?.name ?? "Unknown Account")
                                Text(entry.currencyCode)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\((entry.side == .debit ? String(localized: "Debit") : String(localized: "Credit"))) \(entry.amount.currencyText(code: entry.currencyCode))")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                if entry.currencyCode != CurrencyCode.baseCode {
                                    Text("USD \(entry.baseAmount.currencyText(code: CurrencyCode.baseCode))")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .padding()
                .background(.background)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }
}
