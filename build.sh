#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/local.nicolas.AWDLToggle-$UID/ModuleCache"
identity="${SIGN_IDENTITY:-Apple Development}"
mkdir -p build
# Sign in local temporary storage. iCloud can attach Finder metadata mid-signature.
stage=$(mktemp -d "${TMPDIR:-/tmp}/AWDLBuild.XXXXXXXX")
app="$stage/AWDL Toggle.app"
bin="$app/Contents/MacOS"
services="$app/Contents/Library/LaunchDaemons"
mkdir -p "$bin" "$app/Contents/Resources" "$services"
cp Info.plist "$app/Contents/"
cp Guard/local.nicolas.AWDLToggle.Guard.plist "$services/"
# Get the team ID from a signed local executable, without storing a personal
# certificate or name in the project.
clang -Wall -Wextra -Werror -O2 -c Guard/Guard.c -o build/Guard.o
clang -Wall -Wextra -Werror -O2 -c Guard/Channel.c -o build/Channel.o
printf 'int main(void) { return 0; }\n' | clang -x c - -o build/identity
codesign -f -s "$identity" --timestamp=none build/identity
team=$(codesign -dv build/identity 2>&1 | sed -n 's/^TeamIdentifier=//p')
[[ "$team" =~ ^[A-Z0-9]{10}$ ]] || { echo "Apple signing identity required"; exit 1; }
echo "let signingTeam = \"$team\"" > build/Team.swift
swiftc -O -import-objc-header Guard/Guard.h Guard/{Daemon,Protocol}.swift build/Team.swift build/Guard.o -o "$bin/AWDLGuard"
codesign -f -s "$identity" --timestamp=none --options runtime -i local.nicolas.AWDLToggle.Guard "$bin/AWDLGuard"
swiftc -swift-version 6 -O -import-objc-header Guard/Channel.h Sources/*.swift Guard/Protocol.swift build/Team.swift build/Channel.o -o "$bin/AWDLToggle"
swift Icon.swift
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
codesign -f -s "$identity" --timestamp=none --options runtime "$app"
codesign --verify --strict --deep "$app"
for id in local.nicolas.AWDLToggle local.nicolas.AWDLToggle.Guard; do
    target="$app"
    if [[ "$id" == *.Guard ]]; then target="$bin/AWDLGuard"; fi
    codesign --verify -R="anchor apple generic and certificate leaf[subject.OU] = \"$team\" and identifier \"$id\"" "$target"
done
ditto --noextattr --norsrc "$app" "build/AWDL Toggle.app"
echo "Built $app"
