# EZWallet — Standing Agent Instructions

## Mandatory Auto-Update to GitHub After Every Completed Task

In **every chat session**, whenever you finish implementing a feature, UI change, or bug fix for EZWallet, **automatically publish the update to GitHub** (`https://github.com/SANGDITOIVE/EZWallet`, branch `main`) without waiting for the user to ask:

1. **Verify before release**:
   - Run `D:\SDK\flutter\bin\flutter.bat analyze --no-pub` in `budget/`.
   - Run relevant widget/unit tests (`flutter test`).
2. **Bump version**:
   - Increment `version: X.Y.Z+BUILD` in `budget/pubspec.yaml`.
3. **Build signed Release APK** (fixed keystore `CN=EZwallet` so Android in-app update preserves user data):
   - Run `budget/scripts/build_release_apk.ps1 -VersionName "X.Y.Z" -VersionCode BUILD -Changelog "..."`.
   - Verify the APK signature matches `CN=EZwallet`.
   - Ensure `version.json` at the repo root is updated with the new version, build, sha256, and download URL.
4. **Commit & push safely**:
   - **Never commit secrets**: verify `git status` excludes `*.jks`, `key.properties`, `google-services*.json`, `.groq*.json`.
   - Commit with a clear message, create tag `vX.Y.Z+BUILD`, and push `git push origin main --follow-tags`.
5. **Create GitHub Release & upload APK**:
   - Use GitHub REST API via Python (`urllib.request`) with token retrieved from `git credential fill` (`protocol=https\nhost=github.com\n\n`) to create release `vX.Y.Z+BUILD` (include `sha256: <hash>` + Vietnamese changelog in body) and upload `ezwallet-X.Y.Z+BUILD.apk` as an asset.
   - Verify `https://api.github.com/repos/SANGDITOIVE/EZWallet/releases/latest` returns the new tag and APK asset.

## Plugin UI & Contract Rule

Before creating or modifying any EZWallet plugin (`budget/plugin_samples/**`) or plugin host UI/theme bridge (`budget/lib/v2_features/plugins/**`, `PluginSandboxWebView.kt`), **always read and follow** `budget/PLUGIN_DESIGN_GUIDE.md`. Plugins must consume host-injected `--ez-*` CSS variables and `.ez-*` base classes exclusively (no hardcoded theme hex colors, no emojis, no AI gradients, `tabular-nums` for numbers, flat `0.75px` divider rows).

## Mandatory Google Drive & Delta Sync Coverage Rule

Whenever any new feature, Drift table, user setting, or plugin/asset pack state is added or changed in EZWallet, it **must** be wired into:
- `budget/lib/v2_features/sync/drift_delta_store.dart`
- `budget/lib/v2_features/sync/v2_changelog_recorder.dart`
- Google Drive Backup/Restore flow
with automated round-trip test coverage so backups and multi-device delta sync never drop new user data.

## Future Feature Backlog

- **Ngân sách dùng chung (Shared Budget)**: Legacy Firebase/Cashew Shared Budget code was removed during optimization. Design and implement a clean, decoupled Shared Budget architecture from scratch when prioritized later.

