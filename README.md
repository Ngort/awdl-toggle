# AWDL Toggle

A macOS menu bar app that temporarily turns off Apple Wireless Direct Link (AWDL) while you play. It can help with periodic Wi-Fi stutter during game streaming. **PS Remote Play is included by default.**

**[Download AWDL Toggle for macOS](https://github.com/Ngort/awdl-toggle/releases/latest)** · Apple silicon and Intel · macOS 14 or later

Choose one download under **Assets**. Both contain the same app.

- **Installer (.pkg)** — Open the package and follow the prompts to install AWDL Toggle in Applications for all users. Administrator approval is required.
- **ZIP** — Unzip and move AWDL Toggle.app to Applications yourself.

Open the app from Applications and complete the [one-time helper setup](#one-time-approval). No compiler or developer account is needed. If you already have this version installed, you can skip the installer.

The installer is unsigned. The app is self-signed and has not been notarized by Apple. macOS may block installation or first launch. Review [Apple’s guidance on opening downloaded apps](https://support.apple.com/en-us/102445) before proceeding. Each download includes a separate SHA-256 checksum. Managed Macs may restrict unnotarized apps or background helpers.

<img src="docs/menu.png" alt="AWDL Toggle in Automatic mode with PS Remote Play running" width="348">

## Which games does it recognize?

In **Automatic** mode, two rules work together.

| Rule | When AWDL stays off |
| --- | --- |
| Automatically recognized games | While a game is frontmost and the network path uses Wi-Fi |
| Added Apps | While any app on the list is running, including in the background |

Games qualify automatically if their Info.plist has `LSApplicationCategoryType` set to `public.app-category.games` or `LSSupportsGameMode` set to true. These games don’t need to appear in **Added Apps**.

Use **Add App…** for streaming clients, games without those flags, or games that should stay covered when you switch windows. The list is local to your Mac and matches apps by bundle identifier. The minus button removes the override. PS Remote Play uses `com.playstation.RemotePlay`. Quit it with Command-Q when you’re done, since closing the window can leave it running.

When neither rule applies, the helper restores AWDL if it turned it off. **Keep off** overrides the rules until you change modes or quit. **Disabled** releases control and stays disabled across launches.

## Build from source (optional)

For a local development build, you’ll need macOS 14 or newer, Swift 6, Apple’s command line tools, and an Apple Development signing identity in your keychain. The app and its helper both use that identity. If you have multiple certificates, set `SIGN_IDENTITY` to the one you want to use.

For a first install, run the following in Terminal.

```sh
git clone https://github.com/Ngort/awdl-toggle.git
cd awdl-toggle
./build.sh
mkdir -p "$HOME/Applications"
ditto --noextattr --norsrc "build/AWDL Toggle.app" "$HOME/Applications/AWDL Toggle.app"
open "$HOME/Applications/AWDL Toggle.app"
```

If you already have a copy installed, remove its helper registration and quit the app before replacing it.

## One-time approval

1. Click the menu bar icon with Wi-Fi waves. Choose **Register Helper**.
2. If approval is pending, choose **Open System Settings…**.
3. Under **General → Login Items → Background App Activity**, enable **AWDL Toggle** and authenticate if macOS asks. On some macOS versions the section is called **Allow in the Background**.
4. Reopen the menu and look for **Helper connected**. The separate **Open at Login** switch is optional.

The approval persists across ordinary launches. Moving the app, replacing its helper, or revoking permission can require registration again. To uninstall, turn off **Open at Login**, choose **Manage → Remove Helper Registration**, quit, and move the app to the Trash.

## How it works

A laptop with Wi-Fi waves means AWDL is on. The controller turns green when Automatic mode is keeping AWDL off for a game or an added app. A monochrome controller means AWDL is off without an active game rule, including when you select **Keep off**. An exclamation mark indicates an interface or helper error.

<img src="docs/icons.png" alt="Light and dark menu bars showing a laptop for AWDL on, a green controller for game mode and a monochrome controller for Keep off" width="366">

A bundled LaunchDaemon registered through [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) starts on demand. The menu app and helper check each other’s bundle identifier and signing identity over XPC. The community build pins the certificate shared by that release. Local development builds check the Apple signing team. The helper checks the console user and accepts only hold or release requests. No passwords are stored.

While a hold is active, the helper checks the UP flag on `awdl0` every half second. It releases the hold on disconnect or loss of heartbeats and exits shortly after the last app connection closes. It leaves an initially down interface alone unless macOS brings it up during play.

**AirDrop, Handoff and Sidecar can be unavailable while AWDL is off.** Avoid running multiple AWDL utilities together. AWDL Toggle stands by when it detects AWDL Control. If that happens after signing in, check whether the older app is set to open at login.

To check the interface, run `/sbin/ifconfig awdl0 | head -1` and look for the UP flag. If AWDL stays down after an abnormal shutdown, quit any AWDL utilities and run `sudo /sbin/ifconfig awdl0 up` to restore it.

## Tests

Run `./test.sh --session` on macOS. The tests cover game metadata, focus and network changes, saved apps, mode selection, interface restoration and XPC reconnection. They use a simulated interface and an anonymous listener, so they don’t require administrator access or change network settings.

## Packaging a community build

Run `./release.sh` on a Mac with the Swift 6 toolchain to create a universal ZIP, a macOS installer and SHA-256 checksums under `build/`. This script uses an isolated temporary keychain and a fresh self-signed certificate. It removes the keychain after packaging and verifies both executable architectures and signing requirements after extraction. Each build has a different signing identity. Before updating, remove the previous helper registration, quit the app, then register the new helper after replacing the app.

To package an existing release without changing its signing identity, put the matching ZIP and its `.zip.sha256` file in `build/` and run `./installer.sh`. It checks the ZIP, validates both executables, builds a script-free installer, expands the result, and compares the installed files with the ZIP. The installer leaves helper registration to the app.

## Inspiration

[AWDL Control](https://github.com/james-howard/AWDLControl) inspired the frontmost-game rules and menu bar workflow. [awdl-guard](https://github.com/stefanrenne/awdl-guard) inspired support for keeping AWDL off while a streaming client is open.
