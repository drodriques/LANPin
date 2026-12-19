# Developing LANPin

- `Sources/LANPin` contains the SwiftUI menu, app state and macOS networking integration.
- `Sources/LANPinCore` contains the network profile, IPv4 validation, DHCP restore status and Metro response parsing. The app target builds these sources directly, and Swift Package Manager uses them for the core tests.
- `Tests/LANPinCoreTests` covers subnet and address checks, home Wi-Fi matching, DHCP restore status and Metro response detection.

Open `LANPin.xcodeproj` and build the **LANPin** scheme. Run logic tests from the project root with `swift test`. For a command-line app build:

```sh
xcodebuild -project LANPin.xcodeproj -scheme LANPin -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath build build
```

The app reads active Wi-Fi IPv4 state and DHCP lease metadata for the selected service from System Configuration and reads Wi-Fi identity through Core WLAN. Launch only observes these settings. Applying fixed IP in the current session enables automatic restore on departure from the saved access point. One actor serializes network operations. Apply saves the original IPv4 configuration to an atomic local recovery file before committing a manual address. Restore checks for settings changed outside the app before writing. After restore, polling checks for a usable address and active DHCP lease on the restored service. The app scopes changes to the saved Wi-Fi service and uses macOS Authorization Services. The status probe targets the local Wi-Fi IP and rejects redirects.

Home configuration lives in UserDefaults. A pending DHCP restore record is stored in `~/Library/Application Support/LANPin/`. Neither is part of the repository.

## Versioning and release notes

[LANPin.xcconfig](../LANPin.xcconfig) is the source of truth for releases. Set `MARKETING_VERSION` to the numeric version, `LANPIN_PRERELEASE_SUFFIX` to a suffix such as `-beta.1` (leave it empty for a stable release), and increment `CURRENT_PROJECT_VERSION` for each distributed build.

Xcode writes the numeric version and build number to the standard bundle fields. It also combines the version and suffix in `LANPinReleaseVersion`. Choose **About LANPin** in the menu bar to see the full release label and build number.

1. Move the relevant entries from **Unreleased** in [CHANGELOG.md](../CHANGELOG.md) into the new version section.
2. Build the **Release** configuration from the LANPin Xcode scheme. Check the full version and build number in **About LANPin**, run the tests, and complete the manual checks below.
3. When the release is ready, date the changelog entry and tag the release commit as `v<version>` (for example, `v0.1.0-beta.1`). Use that changelog section for the GitHub release notes and mark beta releases as pre-releases.

## Manual verification

Use a test network with a known available IPv4 address and an administrator account. Keep the recovery instructions open before testing live network writes.

1. Start Metro on port 8082 and verify the URL and status. Stop Metro and verify the status updates.
2. With location access unavailable, verify the app explains why fixed IP is disabled. Repeat on DHCP without a lease and on Wi-Fi away from the saved access point.
3. Save the home access point. Approve apply, verify the Wi-Fi IP and test Metro from the phone. Restore DHCP and verify the lease and IPv4 settings in System Settings. On a test network with DHCP replies disabled after apply, confirm restore reports automatic IPv4 while the address is pending. Leave DHCP disabled for at least 15 seconds, then confirm that LANPin reports no address received. Re-enable replies and check that LANPin reports the lease when it arrives.
4. Repeat and cancel authorization. Verify LANPin reports cancellation and the previous configuration remains usable.
5. Leave the saved access point with fixed IP enabled. Verify automatic DHCP restore, or use the manual restore if authorization expired. Check that a second network displays its assigned address.
6. With a pending restore, force quit LANPin, leave the saved access point and reopen the app. Confirm it displays status without changing the Wi-Fi settings. Choose **Restore Automatic (DHCP)** to verify recovery from the saved record.
