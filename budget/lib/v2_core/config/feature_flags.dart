/// Compile-time and runtime feature flags for v2 Zero-Token Hub.
///
/// Legacy Cashew Google Drive Sync (`sync-*.sqlite` full-DB uploads) MUST stay
/// disabled (`false`) so it never overwrites Phase 2 Delta Sync (`latest_ledger.json`).
const bool kEnableLegacyCashewSync = bool.fromEnvironment(
  'ENABLE_LEGACY_CASHEW_SYNC',
  defaultValue: false,
);

/// Legacy Cashew Firebase shared-budgets sync is disabled by default so the app
/// works 100% offline/zero-backend on personal Google Drive + local SQLite.
const bool kEnableLegacyFirebaseSync = bool.fromEnvironment(
  'ENABLE_LEGACY_FIREBASE_SYNC',
  defaultValue: false,
);

/// Enables the new Phase 2 Delta Sync + Compaction engine.
const bool kEnableV2DeltaSync = bool.fromEnvironment(
  'ENABLE_V2_DELTA_SYNC',
  defaultValue: true,
);

/// Hard invariant: zero AI tokens used for parsing, matching, OCR, or transfer detection.
const bool kZeroTokenLocalOnly = true;
