<p align="center">
  <img src="https://images-bucket.ar212.com/portfolio/mcsrvrs/McSrvrS-iOS-Default-1024%401x.png" alt="McSrvrS app icon" width="160" height="160">
</p>

<h1 align="center">McSrvrS</h1>

<p align="center">
  A native Minecraft: Java Edition server monitor for iPhone, iPad, and Mac.
</p>

McSrvrS keeps your Minecraft servers in one place and shows their latest status, latency, player count, version, message of the day, and connection history. It is built with SwiftUI and uses SwiftData to persist server details and status snapshots locally.

## Features

- Monitor multiple Minecraft: Java Edition servers.
- View latency, version, MOTD, favicon, online players, and player limits.
- Explore historical player counts with interactive Swift Charts.
- Search, filter, reorder, edit, refresh, and remove saved servers.
- Resolve Minecraft DNS SRV records automatically when no port is supplied.
- Use hostnames, IPv4 addresses, IPv6 addresses, and custom ports.
- Configure foreground and background refresh intervals.
- Add configurable small and medium widgets for quick server status checks.
- Open a server directly in the app from its widget.
- Check up to three servers from the macOS menu bar.
- Use the app in English or Simplified Chinese.

## Requirements

- Xcode 26 or later
- iOS 26 or later, or macOS 26 or later

## Getting Started

1. Clone the repository:

   ```bash
   git clone https://github.com/Aaron-212/McSrvrS.git
   cd McSrvrS
   ```

2. Open `McSrvrS.xcodeproj` in Xcode. Swift Package Manager will resolve the DNS resolver dependency automatically.

3. Select the `McSrvrS` scheme, choose an iOS simulator or your Mac, and run the app.

If code signing fails on a physical device, choose your own development team in the app and widget targets. Keep both targets on the same App Group so they can share saved server data.

## Build and Test

Build for the iOS simulator:

```bash
xcodebuild \
  -project McSrvrS.xcodeproj \
  -scheme McSrvrS \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.5' \
  build
```

Build for macOS:

```bash
xcodebuild \
  -project McSrvrS.xcodeproj \
  -scheme McSrvrS \
  -destination 'platform=macOS' \
  build
```

Run the test suite:

```bash
xcodebuild \
  -project McSrvrS.xcodeproj \
  -scheme McSrvrS \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.5' \
  test
```

The test suite uses Swift Testing. `LiveServerPingerTests` contacts a public Minecraft server and therefore requires network access.

## Project Structure

```text
McSrvrS/
├── App/                         App entry point, shared model container, and notifications
├── Domain/
│   ├── Models/                  SwiftData server and status models
│   └── Networking/              Address parsing, SRV resolution, and Java server pinging
├── Features/                    Server list, detail, form, settings, and menu bar views
├── Services/                    Foreground and background refresh coordination
└── Shared/                      Reusable formatting and views
McSrvrS Widgets/                 WidgetKit extension and server-selection intent
McSrvrSTests/                    Unit, protocol, parsing, model, and live-network tests
```

## Built With

- SwiftUI
- SwiftData
- Swift Charts
- WidgetKit and App Intents
- BackgroundTasks
- [swift-async-dns-resolver](https://github.com/apple/swift-async-dns-resolver)

## Contributing

Issues and pull requests are welcome. For UI changes, include screenshots or a screen recording and note which Apple platforms were verified. Please run the relevant build and test commands before submitting a pull request.
