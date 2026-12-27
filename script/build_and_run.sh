#!/usr/bin/env bash
# USAGE: build_and_run.sh [--build-only|--install|--verify|--logs|--telemetry|--debug]
set -euo pipefail

MODE="${1:-run}"
APP_NAME="NetworkModes"
BUNDLE_ID="tools.xyzzy.NetworkModes"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="${NETWORK_MODES_BUILD_BUNDLE:-$ROOT_DIR/dist/$APP_NAME.app}"
CONFIGURATION="${BUILD_CONFIGURATION:-debug}"

# Print the supported build and launch options.
usage() {
    printf 'Usage: %s [--build-only|--install|--verify|--logs|--telemetry|--debug]\n' "$(basename "$0")"
}

# Package a real macOS app with its icon and bundle identity.
build_bundle() {
    cd "$ROOT_DIR"
    swift build -c "$CONFIGURATION"
    local bin_dir iconset commit build_date
    bin_dir="$(swift build -c "$CONFIGURATION" --show-bin-path)"
    commit="$(git rev-parse HEAD 2>/dev/null || printf 'Unavailable')"
    build_date="$(date -u +%F)"
    mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
    cp "$bin_dir/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
    iconset="$ROOT_DIR/.build/AppIcon.iconset"
    mkdir -p "$iconset"
    local size double
    for size in 16 32 128 256 512; do
        double=$((size * 2))
        sips -z "$size" "$size" "$ROOT_DIR/Assets/NetworkModesIcon.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
        sips -z "$double" "$double" "$ROOT_DIR/Assets/NetworkModesIcon.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$iconset" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
    cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$APP_NAME</string>
<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
<key>CFBundleName</key><string>Network Modes</string>
<key>CFBundleDisplayName</key><string>Network Modes</string>
<key>CFBundleVersion</key><string>10</string>
<key>CFBundleShortVersionString</key><string>1.2.0</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSLocationUsageDescription</key><string>Network Modes uses Location Services to identify Wi-Fi access points, check saved locations for automatic switching, and record optional Wi-Fi observations.</string>
<key>NSLocationWhenInUseUsageDescription</key><string>Network Modes uses Location Services to identify Wi-Fi access points, check saved locations for automatic switching, and record optional Wi-Fi observations.</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
    /usr/libexec/PlistBuddy -c "Add :NetworkModesCommit string $commit" "$APP_BUNDLE/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Add :NetworkModesBuildDate string $build_date" "$APP_BUNDLE/Contents/Info.plist"
    if [[ "${GITHUB_REF_TYPE:-}" == tag ]]; then
        /usr/libexec/PlistBuddy -c "Add :NetworkModesReleaseDate string $build_date" "$APP_BUNDLE/Contents/Info.plist"
    fi
    codesign --force --sign - "$APP_BUNDLE"
}

# Build and optionally launch, install, or inspect the app.
main() {
    case "$MODE" in
        -h|--help) usage; return ;;
        run|--build-only|--install|--verify|--logs|--telemetry|--debug) ;;
        *) usage >&2; return 2 ;;
    esac
    if [[ "$MODE" != --build-only || "$APP_BUNDLE" == "$ROOT_DIR/dist/$APP_NAME.app" ]]; then
        pkill -x "$APP_NAME" >/dev/null 2>&1 || true
    fi
    build_bundle
    case "$MODE" in
        --build-only) return ;;
        --install)
            mkdir -p "$HOME/Applications"
            ditto "$APP_BUNDLE" "$HOME/Applications/$APP_NAME.app"
            /usr/bin/open -n "$HOME/Applications/$APP_NAME.app"
            ;;
        --debug) lldb -- "$APP_BUNDLE/Contents/MacOS/$APP_NAME" ;;
        *)
            /usr/bin/open -n "$APP_BUNDLE"
            case "$MODE" in
                --verify) sleep 1; pgrep -x "$APP_NAME" >/dev/null ;;
                --logs|--telemetry) /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\"" ;;
            esac
            ;;
    esac
}

main "$@"
