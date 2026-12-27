<!-- markdownlint-disable MD013 MD033 -->

# Network Modes

<p>
  <img align="left" hspace="20" src="Assets/NetworkModesIcon.png" width="200" alt="Network Modes icon: a cyan shield with a home and Wi-Fi mark" />
  <a href="#install"><img alt="Platform: macOS 14+" src="https://img.shields.io/badge/apple-macOS%2014%2B-lightgrey?logo=apple&amp;logoColor=white" /></a>
  <a href="https://github.com/stephenlclarke/NetworkModes/actions/workflows/ci.yml?query=branch%3Amain"><img alt="CI" src="https://github.com/stephenlclarke/NetworkModes/actions/workflows/ci.yml/badge.svg?branch=main" /></a>
  <a href="https://github.com/stephenlclarke/NetworkModes/actions/workflows/release.yml"><img alt="Release checks" src="https://github.com/stephenlclarke/NetworkModes/actions/workflows/release.yml/badge.svg" /></a>
  <a href="https://github.com/stephenlclarke/NetworkModes/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/stephenlclarke/NetworkModes" /></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/License-MIT-blue.svg" /></a>
</p>

<p>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Quality Gate Status" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=alert_status" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Coverage" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=coverage" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Bugs" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=bugs" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Code Smells" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=code_smells" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Security Rating" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=security_rating" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Maintainability Rating" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=sqale_rating" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Duplicated Lines" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=duplicated_lines_density" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Lines of Code" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=ncloc" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Reliability Rating" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=reliability_rating" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Vulnerabilities" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=vulnerabilities" /></a>
  <a href="https://sonarcloud.io/summary/new_code?id=stephenlclarke_NetworkModes"><img alt="Technical Debt" src="https://sonarcloud.io/api/project_badges/measure?project=stephenlclarke_NetworkModes&amp;metric=sqale_index" /></a>
</p>

<p>
  <img alt="Repo Visitors" src="https://visitor-badge.laobi.icu/badge?page_id=stephenlclarke.NetworkModes" />
</p>
<br clear="left" />

A native macOS menu bar app for switching between saved security profiles. Use Public on an untrusted network, then restore your own Home settings when you return to a trusted network.

## Features

- Switch profiles from the menu bar. No Dock icon or permanent window.
- Create, rename, duplicate, edit and delete profiles in Settings.
- Choose a system symbol, emoji or font glyph for each profile. Select any installed font and use the standard macOS colour picker for symbols and monochrome glyphs. The active profile's icon appears in the menu bar.
- Control the firewall, incoming connections, stealth mode, display timers and screen-lock preferences.
- Keep an original Home snapshot separate from the editable profiles. Recover it even after renaming or deleting Home.
- Check each setting after a switch. See the profile value, the value read from the Mac and whether they match. Restore the previous settings if a switch only partly succeeds.
- Import and export profile backups from Settings. An import keeps the original Home snapshot already on this Mac.
- See nearby Wi-Fi access points, their radio details and optional observation locations. A successful switch remembers the profile for the connected access point.
- Choose whether to get a Public reminder on unfamiliar Wi-Fi or start the app at login.
- Keep profiles on this Mac with private file permissions. No accounts, telemetry or cloud storage.

## Install

Requires macOS 14 or later. Download the app archive from [Releases](https://github.com/stephenlclarke/NetworkModes/releases), unzip it and move **NetworkModes.app** to Applications. Open it and use the shield or house icon in the menu bar.

Settings opens once on first launch. After that the app stays in the menu bar. Open the app again from Applications to bring Settings forward if the icon is hidden among other menu bar items.

GitHub release ZIPs from v1.1.0 contain a Developer ID signed app with Apple's notarisation ticket attached. Development builds and the archives from `make release` use ad-hoc signing for local use. macOS may require you to approve an ad-hoc build in Privacy & Security. Only approve a build whose source and origin you trust.

To build and install from source:

```sh
git clone https://github.com/stephenlclarke/NetworkModes.git
cd NetworkModes
make install
```

## Use

1. On first use, save your current trusted settings as the Home snapshot. The app never replaces an existing snapshot automatically.
2. Choose **Public** from the menu bar on an untrusted network.
3. Choose **Home** when you return to a trusted network. Confirm the change. The saved pre-change values are restored; Home is not a generic preset.
4. Open **Settings** to add profiles for work, travel or other needs. Saving a profile does not apply it.
5. Use **Recover Original Home** to create a profile from the untouched original snapshot.

Under **Icon**, choose **Emoji or glyph**. Enter one character or use the smiley button to open **Emoji & Symbols**. Font and colour controls appear for glyphs. System symbols also have a colour control. Emoji use their native colours.

An administrator request appears when required. The app uses existing authorised `sudo` access if available; otherwise macOS asks for an administrator password. The app does not store passwords or install a privileged background helper.

Choose **About** from the menu bar to see the app icon, contact email, version, source commit and release date. Local builds show the build date.

The menu bar checkmark shows the active profile. Open **Status** for the live firewall and FileVault settings. Choose **Settings…** or press **⌘,** when Network Modes has focus. Settings and About stay open until you close them.

The menu shows when a profile is verified, when a switch is running and when settings differ. It refreshes after wake and network changes. Choose **Last Switch Result…** to compare the requested values with those read back from macOS. The result opens automatically if a setting differs or a step fails. If the switch changed settings before it stopped, **Restore Previous Settings…** applies the values read immediately before the switch. Click a setting name to open its settings pane. The stay-awake row opens that rule in the Network Modes profile. Screen-lock rows report preference values. Device management and other macOS policies can enforce separate lock behaviour.

The profile editor keeps **Save Profile** visible while you scroll and offers common timeouts alongside a custom value. In **Settings → General**, turn on **Launch at Login** if you want the app to start when you sign in.

### Profile backups

Use **Export Profiles…** in the **Profiles** tab to save a JSON backup with your editable profiles and the original Home snapshot. Use **Import Profiles…** to add profiles without applying them. Identical profiles are skipped. If a backup contains an edited copy of an existing profile, both versions are kept.

An import keeps the original Home snapshot and capture date already stored on this Mac. If there is no existing profile library, the import restores the snapshot from the backup. Wi-Fi associations stay on this Mac and are excluded from profile exports.

### Wi-Fi observations and suggestions

In **Settings → Wi-Fi**, turn on **Enable Wi-Fi detection and suggestions** and allow Location Services. The app records the access point you join. Choose **Scan Nearby** to record other visible access points. Select an entry to see its SSID, BSSID, available radio and beacon details, and when the Mac last saw or joined it.

Entries use the access point address (BSSID). Access points with the same SSID appear separately, including separate radios in a mesh network. If the current access point has no association and the Mac's settings match a saved profile, Network Modes records it as the **Observed profile**. The access point still qualifies for the unfamiliar Wi-Fi reminder. Choose **Suggested profile** to set a preference, or **Use default** to clear it. A verified profile switch also remembers the new profile for the access point the Mac stayed connected to during the switch. Older associations saved by name remain visible so you can assign their profiles to specific access points.

Turn on **Record observation locations** to request a location fix when the Mac joins or scans for networks and when a profile switch succeeds. The map shows where the Mac observed the access point, with the time of the fix and estimated accuracy. Double-click a map preview to open an interactive map and network details in a separate window. You can remove the location or the whole observation from its details. Apple Maps can fetch map tiles while you view a saved location.

On an access point without a preferred profile, the menu offers a profile that meets the Public preset's protection requirements if one is available. Choose **Suggest: [profile]** to apply it. The usual confirmation and administrator request still apply to manual switches.

Turn on **Remind me to switch profiles on Wi-Fi** and allow notifications to get a Public reminder on unfamiliar Wi-Fi or a reminder for a saved profile when you return.

To enable automatic switching, select **Current Wi-Fi**, choose its **Suggested profile**, and select **Save Current Location for Automatic Switching**. Then turn on **Switch automatically at saved Wi-Fi locations**. The access point address, Wi-Fi name and security type must match. A location fix must be at most 30 seconds old, and its distance from the saved point plus both accuracy estimates must be at most 150 metres. If the app cannot confirm the location or needs administrator approval, it offers the profile for you to apply. Saved switch locations are local and stay separate from the observation map history.

## Profile settings

| Setting | Public preset | Home |
| --- | --- | --- |
| Firewall | On | Original value |
| Block incoming connections | On | Original value |
| Stealth mode | On | Original value |
| Display on battery / power | 5 minutes | Original values |
| Screen saver | 5 minutes | Original value |
| Password | Required immediately | Original preference keys, including absent keys |
| Existing stay-awake rule | Suspended | Original enabled state |

The optional stay-awake setting uses an existing `local.power-screen` LaunchAgent. It is not installed by this app. A profile which requests it fails before making changes if that rule is missing.

### Scope and limits

Profiles manage the settings in the table. Network-specific auto-join, private Wi-Fi addresses and IP tracking protection remain in macOS Wi-Fi settings. The app provides a link to those settings. A public network's auto-join preference can stay off in every profile.

Blocking incoming connections blocks other devices connecting **into this Mac**, including on a Thunderbolt cable. Outbound SSH and ordinary internet traffic are not intentionally blocked. An attached Mac's own settings are not changed.

This app does not provide a VPN or encrypt an open Wi-Fi network. FileVault status is shown but not changed. iPhone Mirroring, device management and other macOS policies can enforce screen locking independently. A read-back of preference values does not override those policies.

Your original Home snapshot, profiles and remembered Wi-Fi associations are stored at `~/Library/Application Support/NetworkModes/profiles.json`. Wi-Fi observations and their optional locations are saved separately at `~/Library/Application Support/NetworkModes/networks.json`. Export your profiles before deleting the app's support folder. Profile exports include profiles and the original Home snapshot. The local files are never included in app releases or this repository.

## Local development

Swift 6 and the macOS SDK are required. There are no package dependencies.

```sh
make ci             # Lint, tests, core coverage check, app bundle
make run            # Build and launch the menu bar app
make install        # Install in ~/Applications and launch
make release        # Create dist/NetworkModes-macos.zip
make notarize       # Sign, notarise and package into dist/notarised/
```

The project Run action uses `script/build_and_run.sh`. The script also supports `--build-only`, `--verify`, `--logs`, `--telemetry` and `--debug`.

Set `NETWORK_MODES_SIGNING_IDENTITY` to a **Developer ID Application** identity and `NETWORK_MODES_NOTARY_PROFILE` to a Notary Service Keychain profile for `make notarize`. The target also accepts the `APPLE_ID`, `DEVELOPER_TEAM_ID` and `APPLE_NOTARIZATION` environment credentials. It staples Apple's ticket to the app and checks Gatekeeper before creating the ZIP.

The `network-modes` command-line companion supports read-only `status` and first-use `capture-home`. The capture command refuses to replace an existing snapshot.

## CI/CD and SonarQube

- CI builds the app, runs deterministic tests, checks shell/workflow/Markdown syntax, and enforces at least 90% line coverage for `NetworkModesCore`.
- The core includes profile persistence, settings validation, system-state parsing, command construction and the mode applier. Thin SwiftUI views and the command-line entry point are outside that coverage scope and need live UI checks.
- SonarQube Cloud uses project key `stephenlclarke_NetworkModes`, organisation `stephenlclarke`, and the same generic coverage report. CI requires the repository's `SONAR_TOKEN` secret.
- Every authoritative scan uses the full Git commit SHA as `sonar.projectVersion`. The project uses **Previous version** for new code.
- Commit messages use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/). A feature calls for a minor version bump, a fix-only release for a patch bump, and a breaking change for a major bump.
- The read-only Release checks workflow tests and builds each `v*` tag and checks the bundle version. Publish the ZIP from `make notarize` after the checks pass.

## Licence

MIT. See [LICENSE](LICENSE).
