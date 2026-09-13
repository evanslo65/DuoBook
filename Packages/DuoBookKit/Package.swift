// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DuoBookKit",
    platforms: [.iOS(.v26), .macOS(.v14)],
    products: [
        .library(name: "FinancialCore", targets: ["FinancialCore"]),
        .library(name: "LedgerDomain", targets: ["LedgerDomain"]),
        .library(name: "FinancialReporting", targets: ["FinancialReporting"]),
        .library(name: "DuoBookApplication", targets: ["DuoBookApplication"]),
        .library(name: "DuoBookPersistence", targets: ["DuoBookPersistence"])
    ],
    targets: [
        .target(name: "FinancialCore"),
        .target(name: "LedgerDomain", dependencies: ["FinancialCore"]),
        .target(name: "FinancialReporting", dependencies: ["LedgerDomain", "FinancialCore"]),
        .target(name: "DuoBookApplication", dependencies: ["LedgerDomain", "FinancialReporting", "FinancialCore"]),
        .target(name: "DuoBookPersistence", dependencies: ["DuoBookApplication", "LedgerDomain", "FinancialCore", "FinancialReporting"]),
        .testTarget(name: "FinancialCoreTests", dependencies: ["FinancialCore"]),
        .testTarget(name: "LedgerDomainTests", dependencies: ["LedgerDomain", "FinancialCore"]),
        .testTarget(name: "FinancialReportingTests", dependencies: ["FinancialReporting", "LedgerDomain", "FinancialCore"]),
        .testTarget(name: "DuoBookApplicationTests", dependencies: ["DuoBookApplication"]),
        .testTarget(name: "DuoBookPersistenceTests", dependencies: ["DuoBookPersistence", "DuoBookApplication", "FinancialCore", "LedgerDomain", "FinancialReporting"])
    ],
    swiftLanguageModes: [.v6]
)
