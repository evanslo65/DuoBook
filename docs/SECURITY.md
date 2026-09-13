# Security and recovery policy

Design requirements for the single-device release. Verification on supported devices remains pending.

| Threat | Control | Required check |
|---|---|---|
| Shared unlocked phone | Offer immediate, 1, 5 or 15 minute background lock via device-owner authentication with system passcode fallback | Failed authentication leaves the app locked and records intact. Explain the passcode fallback. |
| Exposure outside app | Cover inactive windows, mask monetary and accessibility output, conceal notification detail, require opt-in per external surface | Review switcher, VoiceOver, capture behavior and notification previews. Avoid guarantees about screenshots. |
| Sensitive operation | Fresh authentication for full export, backup, restore, lock or sync changes, secret access and erasure | Cancel before changes. Confirm destructive scope separately. |
| Locked storage | Verify complete file protection on database, sidecars, documents and temporary files. Use Keychain for secrets. | Defer unavailable work until unlocked. Check recovery after interruption. |
| Accidental disclosure | Retain only necessary identifiers and optional last four digits. No banking passwords, full card data, ads, behavioral tracking or financial diagnostics. | Review logs and export scope with synthetic sensitive fields. |
| Imported documents | Delete temporary copies after processing unless protected archival selected | Preserve original external files and retain matching evidence. |
| External service | Require activation and disclose symbols or currency pairs. Keep manual alternatives. | Confirm no balances, financial history, names or personal IDs are transmitted. |

## Recovery paths

Distinguish a local recovery snapshot, an encrypted portable backup, system device backup and later optional sync. Strict local-only mode disables application sync and excludes eligible financial files from cloud backup. Explain the need for independent recovery against device loss.

Use versioned authenticated encrypted backups through an established implementation. Include authoritative ledger data, relationships, attachments, plans, quotes, profiles, reconciliation, audit and relevant settings. Support a portable password, optional independent recovery key and clear warning about loss of both. No developer escrow. Verify compatibility and full recovery on a separate device before adoption. Review concrete key lifecycle and format before V0.5.

Restore into isolation. Reject invalid credentials, incompatible or incomplete input without activation. Validate schema, files, accounting and statements, create protected recovery snapshot, review and confirm replacement. Test interrupted activation. Remind users after substantial change or stale backups.

Warn before plaintext CSV and JSON sharing. Remove temporary exported copies after use. For erasure, preview local and cloud scopes separately, offer backup, authenticate, confirm, execute and verify. Explain external copies and prevent undesired resynchronization.

## V0.5 implementation

The current app requires device-owner authentication with system passcode fallback. The lock interval is device-local and defaults to immediate. Settings requires fresh authentication for data export, backup creation, restore verification and activation, and lock interval changes. The inactive window cover also covers open sheets. [Apple LocalAuthentication](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthentication)

The active SwiftData database and its SQLite sidecars receive Complete Protection and are excluded from system backup. The app declares Complete Protection as its default for new files. The encrypted pre-restore copy is stored in an excluded, protected directory. CSV is a plaintext file saved to the user’s chosen destination after a warning. [Apple file protection](https://developer.apple.com/documentation/foundation/fileprotectiontype/complete)

DuoBook backup format V1 uses Apple CryptoKit AES-256-GCM. The authenticated header contains the format version and a random 16-byte salt. CommonCrypto derives the key with PBKDF2-HMAC-SHA-256 and 600,000 iterations. DuoBook retains no password or encryption key. A backup is limited to 64 MiB and covers the ledger’s stored chart, operations, audit and drafts. It excludes the prototype database and the device’s lock preferences. [Apple CryptoKit AES.GCM](https://developer.apple.com/documentation/cryptokit/aes/gcm) [OWASP password storage guidance](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html)

Restore verifies authenticated decryption, payload versions, relationships, operation identities, audit records, drafts, balances and financial statements before it previews the book. A confirmed replacement first writes one rolling encrypted recovery copy using the supplied backup password. The app can export that copy from Settings. Keep independent backup copies before replacing or deleting data because the rolling copy lives on the device.
