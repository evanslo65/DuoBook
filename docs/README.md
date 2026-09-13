# DuoBook

Personal finance and double-entry accounting for iPhone and iPad · 個人財務與複式記帳

**Specification v1.0** is the approved design baseline. The working app remains a prototype. Start at [progress](docs/PROGRESS.md) for verified work and [roadmap](docs/ROADMAP.md) for the next change.

| Task | Reference |
|---|---|
| Understand the product and terminology | [Product](docs/PRODUCT.md) · [Glossary](docs/GLOSSARY.md) |
| Find a decision or planned check | [Q1–Q455](docs/REQUIREMENTS.md) · [Traceability](docs/TRACEABILITY.md) |
| Change a financial rule | [Accounting](docs/ACCOUNTING.md) · [Verification](docs/TESTING.md) |
| Change boundaries or storage | [Architecture](docs/ARCHITECTURE.md) · [Decisions](docs/adr/README.md) · [Data model](docs/DATA_MODEL.md) |
| Design a workflow | [UX](docs/UX.md) · [Design system](docs/DESIGN_SYSTEM.md) |
| Review operational readiness | [Security](docs/SECURITY.md) · [Performance](docs/PERFORMANCE.md) |
| Review delivered changes | [Changelog](CHANGELOG.md) · [Contributor guide](AGENTS.md) |

## Development

Open the existing PersonalAccounting Xcode project until Q451 is implemented. Target iOS and iPadOS 26+, Swift 6 language mode and a Swift 6.2+ toolchain. See the baseline checklist before changing existing settings or opening a real ledger. No package bootstrap is required for the documentation.

Edit [requirements.json](docs/requirements.json) as the structured source. Retain Q IDs, record superseding decisions and update [accounting policies](docs/ACCOUNTING.md) for algorithm changes. Regenerate both views and verify them from the repository root with Python 3.

```sh
python3 docs/generate.py
python3 docs/generate.py --check
python3 docs/testing/verify_examples.py
```

Keep generated views and their source in the same review. Documentation checks exercise reference arithmetic only. Product acceptance requires the Swift suites and durable evidence described in the testing plan.
