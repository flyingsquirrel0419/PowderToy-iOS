# iOS smoke checks

On macOS with Xcode command-line tools and Python 3, check the device IPA
before distribution:

    python3 ports/ios-smoke/verify-ipa.py path/to/PowderToy-unsigned.ipa

Pass matching `--bundle-id` and `--min-ios` arguments for a customized
build. This checks the archive and device binary, not installability or runtime
behavior. The device IPA does not run on the Simulator, even on an arm64 Mac:
a Simulator build needs its own SDK and dependencies built for that platform.
Discover installed runtimes with `xcrun simctl list runtimes`; do not infer that
a runtime is installed just because `xcrun --sdk iphonesimulator --show-sdk-path`
returns a directory.

For physical-device validation, sign the device bundle with the owner's
authorized development identity and profile, then install and launch it on
a connected test device. Verify:

1. The simulation screen appears in landscape and the brush cursor follows a
   drag at the center and near the edges.
2. Select a material, then drag to place it. Confirm the UI tap changes the
   selected material without placing pixels through the panel.
3. Pause and resume, then make and open one local save.
4. Send the app to the background and return; confirm the simulation and touch
   still respond. Relaunch and verify the save persists.

Record the iOS version, device model, bundle version, and which cases passed.
Do not infer runtime success from archive or compilation checks.
