# LANPin

LANPin is a native macOS menu bar utility for checking your Wi-Fi address and Metro status. It can copy the URL you need on a physical iPhone, and it can apply a fixed IPv4 address on a saved home access point and restore the previous DHCP settings.

The first beta is **0.1.0-beta.1**. See the [release notes](CHANGELOG.md).

## Build and install

1. Open `LANPin.xcodeproj` in Xcode 16 or later on a Mac running macOS 14 or later.
2. Select the **LANPin** scheme and **My Mac**, then choose **Product → Run**. Look for the pin icon in the menu bar.
3. To keep a local copy, choose **Product → Show Build Folder in Finder**, find `Products/Debug/LANPin.app`, and copy it to **Applications**. Quit the Xcode-launched copy before opening the installed copy.

The project uses local signing. You can build it without a paid Apple Developer membership. The app has no third-party dependencies.

## Use with Metro

Run Metro on your Mac, open LANPin, and choose **Copy Metro URL**. The default port is **8082**. LANPin checks `/status` at the Mac's Wi-Fi address. To verify reachability from the iPhone itself, open that same status URL in Safari on the phone while it is connected to the same network.

A router DHCP reservation works with LANPin's status display while the Mac stays on automatic IPv4. If you use LANPin's fixed-IP toggle, follow the address-selection and recovery steps in the [user guide](docs/USER_GUIDE.md).

See [Development](docs/DEVELOPMENT.md) for the source layout, tests and a manual verification checklist.

## License

[MIT](LICENSE)
