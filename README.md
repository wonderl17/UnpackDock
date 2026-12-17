# UnpackDock

Find unpacked browser extensions across your projects and keep them in one Finder folder. A native macOS app for people who build extensions or use several browser profiles.

[Releases](https://github.com/wonderl17/UnpackDock/releases) · [简体中文](README.zh-CN.md) · macOS 14+ · SwiftUI · MIT

![UnpackDock shows a sample extension, its build folder and its symlink](Docs/library-en.png)

## Install

UnpackDock runs on Apple silicon and Intel Macs with macOS 14 or later. Download [UnpackDock-macOS.dmg](https://github.com/wonderl17/UnpackDock/releases/latest/download/UnpackDock-macOS.dmg), open the disk image and drag **UnpackDock** into **Applications**. Eject the disk image and launch the app from Applications.

**First launch on macOS.** The DMG is unsigned. The app uses an ad hoc signature with no Developer ID and has not been notarized by Apple. macOS may block the first launch. Only if you trust this download, follow [Apple’s instructions](https://support.apple.com/en-us/102445) under **System Settings → Privacy & Security → Open Anyway**.

You can also [build from source](#development).

## Get started

1. Choose a dedicated folder for symlinks. Existing symlinks appear immediately. Ordinary files and folders are left alone.
2. Drop one or more local project folders onto the window or press **⌘N**. Review the detected builds. For each new name, the app suggests one complete build, preferring production output such as **.output/chrome-mv3** or **dist**. You can select other variants.
3. Add the selected links. The original files stay in place. For a name collision UnpackDock appends a number.
4. Open **chrome://extensions** and enable developer mode. Drag a sidebar item or its detail card onto the page, one at a time. Alternatively, copy the build path with **⇧⌘C**, click **Load unpacked**, press **⇧⌘G** and paste the path. See the [Chrome guide](https://developer.chrome.com/docs/extensions/get-started/tutorial/hello-world#load-unpacked).

Drag and copy use the resolved build directory. After a rebuild at the same path, refresh the extension in the browser when required. If the build moves, relink it in UnpackDock and load the new directory in the browser. Relinking does not change existing browser registrations.

## How the library works

- The library is an ordinary folder. You can use it without the app. Only the last library path is saved in user preferences. **⌘O** switches libraries. To pick an existing library at launch, run `open dist/UnpackDock.app --args --library "/absolute/path/to/library"`.
- Use a dedicated folder. Every visible top-level symlink is treated as a library entry, including broken ones. The remove command asks for confirmation and unlinks only the selected entry. The target stays on disk.
- The app refreshes on activation and **⌘R**. A local check covers the manifest and common declared files such as workers, popups, icons and content scripts. It skips wildcard resources and external URLs. A passing check cannot guarantee browser compatibility or code safety. Load only projects you trust.
- Scans run on demand, up to eight directory levels and 12,000 folders. They skip nested symlinks, common dependencies and most hidden folders, with an exception for **.output**. Select a smaller subtree if a build is missing.
- The app reads no browser profiles and executes no extension scripts. It has no network client or telemetry. It does not install, enable or reload extensions for you.

## Development

Use Xcode 15 or later with the macOS SDK. The package has no third-party dependencies.

```sh
git clone https://github.com/wonderl17/UnpackDock.git
cd UnpackDock
swift test --filter LibraryTests
./Tools/build-app.sh
open dist/UnpackDock.app
```

**Sources/LibraryKit** contains discovery, file checks and symlink operations. **Sources/UnpackDock** contains the SwiftUI app. By default the script builds an ad hoc signed app for the host architecture. Run `./Tools/build-app.sh --dmg` for a universal disk image. Set `UNPACKDOCK_SIGN_IDENTITY` to the name of a local Developer ID Application identity to sign the build for distribution. [Apple notarization](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow) is a separate step.

Changes to library operations should include a temporary-directory test. Keep real extension code, browser profiles and personal paths out of examples.

[MIT license](LICENSE)
