# Zenda

Zenda is a fully offline note app for Android by ArasWorks.

- Package: `com.arasworks.zenda`
- Source: https://github.com/mericate/Zenda-II
- Android only, no account, no cloud, no AI, no internet permission.
- Several local workspaces (tap the workspace name at the top of the home page).

## Based on AppFlowy

Zenda is a modified version of [AppFlowy](https://github.com/AppFlowy-IO/AppFlowy)
(version 0.15.3), © AppFlowy-IO and contributors, licensed under the
**GNU Affero General Public License v3.0** (see [LICENSE](LICENSE)).
Zenda's changes are released under the same license, and the complete source
code is in this repository.

Main changes from AppFlowy:

- App name, package name, icon and signing key changed to Zenda.
- Sign-in, AppFlowy Cloud, sync, AI features, update checks, publishing and
  sharing links removed; the release APK has no network permission.
- New design (dark and light theme), Turkish translation, per-workspace
  trash and an English sample workspace.
- The home page shows the workspace name instead of the user avatar; local
  workspaces can be created, renamed, deleted and switched.
- iOS, macOS, Linux, Windows and web builds removed.

## Building

GitHub Actions (`.github/workflows/android.yml`) builds the Rust core with
`cargo ndk`, builds the APKs with Flutter 3.27.4 and tests them on an Android
emulator.
