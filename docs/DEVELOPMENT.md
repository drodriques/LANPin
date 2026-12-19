# Developing LANPin

- `Sources/LANPin` contains the SwiftUI menu, app state and macOS networking integration.
- `Sources/LANPinCore` contains the network profile, IPv4 validation and Metro response parsing. The app target builds these sources directly, and Swift Package Manager uses them for the core tests.
- `Tests/LANPinCoreTests` covers subnet and address checks, home Wi-Fi matching, and Metro response detection.

Open `LANPin.xcodeproj` and build the **LANPin** scheme. Run logic tests from the project root with `swift test`. For a command-line app build:

```sh
xcodebuild -project LANPin.xcodeproj -scheme LANPin -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath build build
```

The app reads active Wi-Fi IPv4 state from System Configuration and reads Wi-Fi identity through Core WLAN. One actor serializes network operations. Apply saves the original IPv4 configuration to an atomic local recovery file before committing a manual address. Restore checks for settings changed outside the app before writing. The app scopes changes to the saved Wi-Fi service and uses macOS Authorization Services. The status probe targets the local Wi-Fi IP and rejects redirects.

Home configuration lives in UserDefaults. A pending DHCP restore record is stored in `~/Library/Application Support/LANPin/`. Neither is part of the repository.

## Manual verification

Use a test network with a known available IPv4 address and an administrator account. Keep the recovery instructions open before testing live network writes.

1. Start Metro on port 8082 and verify the URL and status. Stop Metro and verify the status updates.
2. With location access unavailable, verify the app can still show the Wi-Fi IPv4 address when available and keeps the fixed-IP control unavailable.
3. Save the home access point. Approve apply, verify the Wi-Fi IP and test Metro from the phone. Restore DHCP, then verify the settings and connectivity in System Settings.
4. Repeat and cancel authorization. Verify LANPin reports cancellation and the previous configuration remains usable.
5. Leave the saved access point with fixed IP enabled. Verify automatic DHCP restore, or use the manual restore if authorization expired. Check that a second network displays its assigned address.
6. Quit and reopen with a pending restore as a recovery test. Confirm the app can recover from its saved record or by restoring DHCP in System Settings.
