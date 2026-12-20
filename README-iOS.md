# The Powder Toy for iPhone and iPad

An unofficial native port of [The Powder Toy](https://github.com/The-Powder-Toy/The-Powder-Toy), the falling-sand sandbox. The goal is to run the simulation directly on the device, not stream the desktop game or emulate a PC.

| Target | Status |
| --- | --- |
| iPhone/iPad device build | arm64, built against the iPhoneOS SDK |
| Minimum iOS/iPadOS declared by the build | 16.0 by default; not a verified compatibility range |
| Installation | The IPA is **unsigned for distribution**. A normal Apple development signature and matching provisioning are required before installation. |
| Real-device gameplay | Not certified by CI: installation, first launch, touch behavior, and suspension/resume must be checked on an iPhone/iPad. |
| Desktop parity | Not claimed. This initial build disables HTTP and Lua; online save browsing, account functionality, and Lua scripts are outside its scope. |

## Build locally

On macOS with Xcode and its iPhoneOS SDK configured:

```sh
xcrun --sdk iphoneos --show-sdk-path
brew install meson ninja pkg-config cmake
bash ports/ios/build.sh
```

The script obtains target libraries separately from your macOS Homebrew libraries. The default output is `.build-ios/PowderToy-unsigned.ipa`. Set `IOS_BUILD_DIR` to build in a different directory. Set `IOS_BUNDLE_ID` if your signing team requires a different identifier. If dependencies, SDK, architecture, or minimum OS change, use a new build directory so Meson does not reuse an incompatible cross-configuration.

## GitHub Actions

Run **iOS unsigned build** from the repository's Actions view or use a matching branch/PR trigger. Download the `PowderToy-ios-arm64-unsigned` artifact and extract it to get the actual IPA, its SHA-256 checksum, license, and source commit. The workflow does not create a GitHub Release and does not need Apple credentials or signing secrets.

```sh
shasum -a 256 -c PowderToy-unsigned.ipa.sha256
```

CI checks that the archive has the expected app bundle, the executable is arm64 for iOS devices rather than for macOS or Simulator, and the bundle has no distribution provisioning metadata. These checks do **not** establish installation or runtime correctness. The archive is not an App Store build.

## Device smoke check

After signing and installing with your regular development workflow, open the app, add a few different materials, and check that drawing follows your finger across the full simulation area. Save a simulation locally, then tap the folder (Open) button to load it again; no keyboard modifier is needed in this offline iOS build. Verify that after pausing or reopening the app, the local save remains available. Include the device model, iOS version, and source commit when reporting a problem.

## Credits and license

The Powder Toy belongs to its original authors and contributors. This independent port is derived from that project and retains its [GNU GPL version 3 license](LICENSE). For binary redistribution, preserve original notices and provide the corresponding source and build instructions for that exact binary under the applicable license terms. Direct issues about this port to the fork rather than the upstream desktop project.
