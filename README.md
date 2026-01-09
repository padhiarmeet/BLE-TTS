# BLE TTS App - Darshan

A modern Flutter application that combines Bluetooth Low Energy (BLE) connectivity with Text-to-Speech (TTS) functionality. Stream synthesized speech to Bluetooth devices with a beautiful Spotify-inspired interface.

## ✨ Features

- 🔍 **BLE Device Discovery** - Scan and discover nearby Bluetooth Low Energy devices
- 🔊 **Text-to-Speech** - Convert text to speech using Flutter TTS
- 📡 **Audio Streaming** - Stream TTS audio to connected BLE devices
- 🎨 **Modern UI** - Spotify-inspired dark theme with Material 3 design
- 📱 **Cross-Platform** - Works on Android, iOS, Windows, macOS, Linux, and Web

## 🚀 Getting Started

### Prerequisites

- Flutter SDK (3.9.0 or higher)
- Dart SDK
- A device or emulator with Bluetooth capabilities

### Installation

1. **Clone the repository** (or navigate to the project directory)

2. **Install dependencies**:
   ```bash
   flutter pub get
   ```

3. **Verify everything is working**:
   ```bash
   flutter analyze
   ```
   You should see: `No issues found!`

### Running the App

**On your preferred platform**:
```bash
flutter run
```

**For a specific platform**:
```bash
# Android
flutter run -d android

# iOS
flutter run -d ios

# Windows
flutter run -d windows

# Web
flutter run -d chrome
```

## 📱 How to Use

1. **Launch the app** - You'll see a dark-themed interface with a green accent color
2. **Tap the refresh button** (bottom-right) to start scanning for BLE devices
3. **Select a device** from the list by tapping on it
4. **Enter your text** in the input field at the bottom
5. **Tap "Send"** to convert the text to speech and stream it to the BLE device

## 🏗️ Project Structure

```
lib/
├── main.dart          # App entry point and configuration
└── home.dart          # Main BLE TTS interface
```

## 🔧 Dependencies

- **flutter_blue_plus** - Bluetooth Low Energy connectivity
- **flutter_tts** - Text-to-Speech synthesis
- **cupertino_icons** - iOS-style icons

## 📋 License Compliance

This app uses the **free license** of FlutterBluePlus, which is appropriate for:
- ✅ Individuals
- ✅ Nonprofits
- ✅ Educational institutions
- ✅ Small organizations (<50 employees)

For commercial use with ≥50 employees, you'll need to upgrade to a commercial license.

## 🐛 Troubleshooting

### Bluetooth Permissions

**Android**: Add these permissions to `android/app/src/main/AndroidManifest.xml`:
```xml
<uses-permission android:name="android.permission.BLUETOOTH" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" />
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
```

**iOS**: Add to `ios/Runner/Info.plist`:
```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app needs Bluetooth to connect to BLE devices</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>This app needs Bluetooth to connect to BLE devices</string>
```

### No Devices Found

- Make sure Bluetooth is enabled on your device
- Ensure the BLE device you're looking for is powered on and in pairing mode
- Check that location services are enabled (required for BLE scanning on Android)

## 🎨 Customization

### Change Theme Colors

Edit `lib/main.dart`:
```dart
colorScheme: ColorScheme.fromSeed(
  seedColor: const Color(0xFF1DB954), // Change this color
  brightness: Brightness.dark,
),
```

### Customize TTS Settings

Edit `lib/home.dart` in the `_initTts()` method:
```dart
await _tts.setLanguage("en-US");  // Change language
await _tts.setSpeechRate(0.5);    // Adjust speed
await _tts.setPitch(1.0);         // Adjust pitch
```

## 📚 Resources

- [Flutter Documentation](https://docs.flutter.dev/)
- [FlutterBluePlus Documentation](https://pub.dev/packages/flutter_blue_plus)
- [Flutter TTS Documentation](https://pub.dev/packages/flutter_tts)

## 🔄 Recent Updates

All errors have been fixed! See [FIXES_SUMMARY.md](FIXES_SUMMARY.md) for details on what was corrected.

---

**Status**: ✅ Ready to run - No issues found!
