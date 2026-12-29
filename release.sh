#!/bin/bash
# Package a universal, self-signed community build. This is not notarization.
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/local.nicolas.AWDLToggle-$UID/ModuleCache"
mkdir -p build
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+(\.[0-9]+)+$ ]]
stage=$(mktemp -d "${TMPDIR:-/tmp}/AWDLRelease.XXXXXXXX")
app="$stage/AWDL Toggle.app"
bin="$app/Contents/MacOS"
services="$app/Contents/Library/LaunchDaemons"
mkdir -p "$bin" "$app/Contents/Resources" "$services"
cp Info.plist "$app/Contents/"
cp Guard/local.nicolas.AWDLToggle.Guard.plist "$services/"
swift Icon.swift
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"

# Use an isolated, disposable identity. The private key stays outside the
# build tree. No trust changes or personal certificates are needed.
private=$(mktemp -d "${TMPDIR:-/tmp}/AWDLSigning.XXXXXXXX")
keychain="$private/release.keychain-db"
cleanup() {
    if [[ -f "$keychain" ]]; then security delete-keychain "$keychain"; fi
    /bin/rm -f "$private/private.pem" "$private/public.pem" "$private/signing.p12"
    /bin/rmdir "$private"
}
trap cleanup EXIT
(
    umask 077
    /usr/bin/openssl req -x509 -newkey rsa:3072 -sha256 -nodes -days 1825 \
        -subj "/CN=AWDL Toggle Community Build $version" \
        -addext "basicConstraints=critical,CA:FALSE" \
        -addext "keyUsage=critical,digitalSignature" \
        -addext "extendedKeyUsage=critical,codeSigning" \
        -keyout "$private/private.pem" -out "$private/public.pem"
)
# This is the certificate identifier used by codesign and macOS requirements.
fingerprint=$(/usr/bin/openssl x509 -in "$private/public.pem" -noout -fingerprint -sha1 | cut -d= -f2 | tr -d :)
[[ "$fingerprint" =~ ^[0-9A-F]{40}$ ]]
echo "let releaseCertificate = \"$fingerprint\"" > "$stage/Certificate.swift"

for arch in arm64 x86_64; do
    target="$arch-apple-macosx$MACOSX_DEPLOYMENT_TARGET"
    flags=(-target "$target" -O -D COMMUNITY_RELEASE "$stage/Certificate.swift" Guard/Protocol.swift)
    clang -target "$target" -Wall -Wextra -Werror -O2 -c Guard/Guard.c -o "$stage/Guard-$arch.o"
    clang -target "$target" -Wall -Wextra -Werror -O2 -c Guard/Channel.c -o "$stage/Channel-$arch.o"
    swiftc "${flags[@]}" -import-objc-header Guard/Guard.h Guard/Daemon.swift \
        "$stage/Guard-$arch.o" -o "$stage/guard-$arch"
    swiftc "${flags[@]}" -swift-version 6 -import-objc-header Guard/Channel.h Sources/*.swift \
        "$stage/Channel-$arch.o" -o "$stage/app-$arch"
done
lipo -create "$stage"/guard-{arm64,x86_64} -output "$bin/AWDLGuard"
lipo -create "$stage"/app-{arm64,x86_64} -output "$bin/AWDLToggle"

password=$(/usr/bin/openssl rand -hex 28)
/usr/bin/openssl pkcs12 -export -inkey "$private/private.pem" -in "$private/public.pem" \
    -out "$private/signing.p12" -passout stdin <<< "$password"
security create-keychain -p "$password" "$keychain"
security unlock-keychain -p "$password" "$keychain"
security import "$private/signing.p12" -k "$keychain" -P "$password" -x -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$keychain" >/dev/null
unset password
sign=(codesign --force --keychain "$keychain" -s "$fingerprint" --options runtime --timestamp=none)
"${sign[@]}" -i local.nicolas.AWDLToggle.Guard "$bin/AWDLGuard"
"${sign[@]}" "$app"

# Check the peer requirement with a signed anonymous XPC listener. Neither
# the test binary nor its simulated interface is packaged in the app.
clang -Wall -Wextra -Werror -DTESTING -c Guard/Guard.c -o "$stage/MockGuard.o"
swiftc -D TESTING -D COMMUNITY_RELEASE -Xcc -DTESTING -import-objc-header Guard/Guard.h \
    Guard/Daemon.swift Guard/Protocol.swift "$stage/Certificate.swift" Sources/Games.swift \
    Tests/Tests.swift "$stage/MockGuard.o" -o "$stage/ConnectionTest"
"${sign[@]}" -i local.nicolas.AWDLToggle.ConnectionTest "$stage/ConnectionTest"
"$stage/ConnectionTest" --session

asset="AWDL-Toggle-$version-universal.zip"
ditto -c -k --keepParent --noextattr --norsrc "$app" "$stage/$asset"
ditto -x -k "$stage/$asset" "$stage/check"
unpacked="$stage/check/AWDL Toggle.app"
codesign --verify --strict --deep --all-architectures "$unpacked"
for id in local.nicolas.AWDLToggle local.nicolas.AWDLToggle.Guard; do
    target="$unpacked"
    if [[ "$id" == *.Guard ]]; then target="$unpacked/Contents/MacOS/AWDLGuard"; fi
    codesign --verify --all-architectures -R="certificate leaf = H\"$fingerprint\" and identifier \"$id\"" "$target"
done
for file in "$unpacked"/Contents/MacOS/*; do
    architectures=" $(lipo -archs "$file") "
    [[ "$architectures" == *" arm64 "* && "$architectures" == *" x86_64 "* ]]
done
cp "$stage/$asset" build/
(cd build && shasum -a 256 "$asset" > "$asset.sha256" && shasum -a 256 -c "$asset.sha256")
echo "Built build/$asset"
./installer.sh
