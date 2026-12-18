<!-- markdownlint-disable MD013 MD033 -->

# Network Modes

<p>
  <img align="left" hspace="20" src="Assets/NetworkModesIcon.png" width="200" alt="Network Modes icon: a cyan shield with a home and Wi-Fi mark" />
  <a href="https://github.com/stephenlclarke/NetworkModes/actions/workflows/ci.yml?query=branch%3Amain"><img alt="CI" src="https://github.com/stephenlclarke/NetworkModes/actions/workflows/ci.yml/badge.svg?branch=main" /></a>
  <a href="https://github.com/stephenlclarke/NetworkModes/actions/workflows/release.yml"><img alt="Release" src="https://github.com/stephenlclarke/NetworkModes/actions/workflows/release.yml/badge.svg" /></a>
  <a href="https://github.com/stephenlclarke/NetworkModes/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/stephenlclarke/NetworkModes" /></a>
  <a href="#install"><img alt="Platform: macOS 14 or later" src="https://img.shields.io/badge/platform-macOS%2014%2B-lightgrey?logo=apple" /></a>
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
- Read the live settings after each change. A profile is shown as active only when its managed settings match.
- Keep profiles on this Mac with private file permissions. No accounts, telemetry or cloud storage.

## Install

Requires macOS 14 or later. Download the app archive from [Releases](https://github.com/stephenlclarke/NetworkModes/releases), unzip it and move **NetworkModes.app** to Applications. Open it and use the shield or house icon in the menu bar.

Settings opens once on first launch. After that the app stays in the menu bar. Open the app again from Applications to bring Settings forward if the icon is hidden among other menu bar items.

Builds are ad-hoc signed for local use. They are not Developer ID signed or notarised. macOS may require you to approve the downloaded app in Privacy & Security. Only approve a build whose source and origin you trust.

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

Under **Icon**, choose **Emoji or font glyph**, enter a character, or open **Emoji & Symbols**. The Font selector lists the installed font families. The colour picker is disabled for emoji because they use their native colours. It remains available for font glyphs and system symbols.

An administrator request appears when required. The app uses existing authorised `sudo` access if available; otherwise macOS asks for an administrator password. The app does not store passwords or install a privileged background helper.

Choose **About** from the menu bar to see the app icon, contact email, version, source commit and release date. Local builds show the build date.

The menu bar checkmark shows the active profile. Open **Status** for the live firewall and FileVault settings. Choose **Settings…** or press **⌘,** when Network Modes has focus. Settings and About stay open until you close them.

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

Your original Home snapshot and profiles are stored at `~/Library/Application Support/NetworkModes/profiles.json`. Back up that file before deleting the app's support folder. It contains local preferences, not Wi-Fi passwords. It is never included in app releases or this repository.

## Local development

Swift 6 and the macOS SDK are required. There are no package dependencies.

```sh
make ci             # Lint, tests, core coverage check, app bundle
make run            # Build and launch the menu bar app
make install        # Install in ~/Applications and launch
make release        # Create dist/NetworkModes-macos.zip
```

The project Run action uses `script/build_and_run.sh`. The script also supports `--build-only`, `--verify`, `--logs`, `--telemetry` and `--debug`.

The `network-modes` command-line companion supports read-only `status` and first-use `capture-home`. The capture command refuses to replace an existing snapshot.

## CI/CD and SonarQube

- CI builds the app, runs deterministic tests, checks shell/workflow/Markdown syntax, and enforces at least 90% line coverage for `NetworkModesCore`.
- The core includes profile persistence, settings validation, system-state parsing, command construction and the mode applier. Thin SwiftUI views and the command-line entry point are outside that coverage scope and need live UI checks.
- SonarQube Cloud uses project key `stephenlclarke_NetworkModes`, organisation `stephenlclarke`, and the same generic coverage report. CI requires the repository's `SONAR_TOKEN` secret.
- Every authoritative scan uses the full Git commit SHA as `sonar.projectVersion`. The project uses **Previous version** for new code.
- Tags matching `v*` build a release archive and publish a GitHub release. Manual Release runs only upload an artifact.

## Licence

MIT. See [LICENSE](LICENSE).
