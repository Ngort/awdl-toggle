#!/bin/bash
# Build the installer from the release ZIP so both downloads carry exactly
# the same app and helper signatures. No installer scripts run as root.
set -euo pipefail
cd "$(dirname "$0")"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+(\.[0-9]+)+$ ]]
base="AWDL-Toggle-$version-universal"
zip="$base.zip"
pkg="$base.pkg"
work=$(mktemp -d "${TMPDIR:-/tmp}/AWDLInstaller.XXXXXXXX")
trap '/bin/rm -rf "$work"' EXIT

if [[ ! -f "build/$zip" || ! -f "build/$zip.sha256" ]]; then
    echo "Run ./release.sh first or place the matching release ZIP and checksum in build/." >&2
    exit 1
fi
(cd build && shasum -a 256 -c "$zip.sha256")
ditto -x -k "build/$zip" "$work/archive"
app="$work/archive/AWDL Toggle.app"
[[ ! -L "$app" && -d "$app" ]]
[[ $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist") == "$version" ]]
[[ $(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist") == local.nicolas.AWDLToggle ]]
codesign --verify --deep --strict --all-architectures "$app"
for file in AWDLToggle AWDLGuard; do
    architectures=" $(lipo -archs "$app/Contents/MacOS/$file") "
    [[ "$architectures" == *" arm64 "* && "$architectures" == *" x86_64 "* ]]
done

# Stage only the app. Install to a fixed path and replace the whole bundle on
# upgrade, so an old signature or stale helper cannot be merged into the app.
mkdir -p "$work/root" "$work/packages"
ditto --noextattr --norsrc "$app" "$work/root/AWDL Toggle.app"
components="$work/components.plist"
pkgbuild --analyze --root "$work/root" "$components"
[[ $(plutil -extract 0.RootRelativeBundlePath raw "$components") == "AWDL Toggle.app" ]]
plutil -replace 0.BundleIsRelocatable -bool false "$components"
plutil -replace 0.BundleIsVersionChecked -bool true "$components"
plutil -replace 0.BundleOverwriteAction -string upgrade "$components"
pkgbuild --root "$work/root" --component-plist "$components" \
    --identifier local.nicolas.AWDLToggle.pkg --version "$version" \
    --install-location /Applications --ownership recommended "$work/packages/AWDLToggle.pkg"
productbuild --distribution Installer/Distribution.xml --resources Installer/Resources \
    --package-path "$work/packages" "$work/$pkg"

# Validate the finished product without installing over a working app.
pkgutil --expand-full "$work/$pkg" "$work/expanded"
component="$work/expanded/AWDLToggle.pkg"
[[ ! -e "$component/Scripts" ]]
[[ $(xmllint --xpath 'string(/pkg-info/@install-location)' "$component/PackageInfo") == /Applications ]]
[[ $(xmllint --xpath 'string(/pkg-info/@version)' "$component/PackageInfo") == "$version" ]]
diff -qr "$work/root" "$component/Payload"
codesign --verify --deep --strict --all-architectures "$component/Payload/AWDL Toggle.app"
cp "$work/$pkg" build/
(cd build && shasum -a 256 "$pkg" > "$pkg.sha256" && shasum -a 256 -c "$pkg.sha256")
echo "Built build/$pkg"
