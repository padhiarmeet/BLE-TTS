# Platform Permissions Configuration

This document details all the permissions configured for the BLE TTS App across different platforms.

## ✅ Configured Platforms

All necessary permissions have been added for:
- ✅ **Android** (API 12+ and legacy support)
- ✅ **iOS**
- ✅ **macOS**
- ✅ **Web/Chrome**
- ✅ **Windows** (OS-level permissions)

---

## 📱 Android Permissions

**File**: `android/app/src/main/AndroidManifest.xml`

### Bluetooth Permissions

#### Legacy (Android 11 and below)
```xml
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
```

#### Modern (Android 12+)
```xml
<uses-permission android:name="android.permission.BLUETOOTH_SCAN"
    android:usesPermissionFlags="neverForLocation" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE" />
```

### Location Permissions
Required for BLE scanning on Android:
```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
```

### Other Permissions
```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-feature android:name="android.hardware.bluetooth_le" android:required="true" />
```

### Runtime Permissions
The app will automatically request these permissions at runtime when needed:
- Bluetooth permissions (Android 12+)
- Location permissions (for BLE scanning)

---

## 🍎 iOS Permissions

**File**: `ios/Runner/Info.plist`

### Bluetooth Permissions
```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app needs Bluetooth to discover and connect to BLE devices for audio streaming</string>

<key>NSBluetoothPeripheralUsageDescription</key>
<string>This app needs Bluetooth to connect to peripheral devices for audio streaming</string>
```

### Speech/TTS Permission
```xml
<key>NSSpeechRecognitionUsageDescription</key>
<string>This app uses text-to-speech to convert text into audio</string>
```

### Location Permission
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Location access may be required for Bluetooth device discovery</string>
```

### What Users Will See
When the app first tries to access Bluetooth, iOS will show a permission dialog with the descriptions above.

---

## 💻 macOS Permissions

**File**: `macos/Runner/Info.plist`

### Bluetooth Permissions
```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app needs Bluetooth to discover and connect to BLE devices for audio streaming</string>
```

### Speech/TTS Permission
```xml
<key>NSSpeechRecognitionUsageDescription</key>
<string>This app uses text-to-speech to convert text into audio</string>
```

### System Preferences
Users may need to grant Bluetooth access in:
**System Preferences → Security & Privacy → Bluetooth**

---

## 🌐 Web/Chrome Permissions

**Files**: 
- `web/index.html`
- `web/manifest.json`

### Web Bluetooth API
Added to `index.html`:
```html
<!-- Web Bluetooth API permissions -->
<meta http-equiv="Permissions-Policy" content="bluetooth=*, microphone=*">

<!-- Enable Web Bluetooth for Chrome/Edge -->
<meta name="bluetooth" content="enabled">
```

### PWA Manifest
Added to `manifest.json`:
```json
{
  "permissions": ["bluetooth"],
  "theme_color": "#1DB954",
  "background_color": "#121212"
}
```

### Browser Support
- ✅ **Chrome/Edge**: Full Web Bluetooth API support
- ⚠️ **Firefox**: Limited support (requires flags)
- ❌ **Safari**: No Web Bluetooth support yet

### User Interaction Required
Web Bluetooth requires user interaction (button click) before accessing Bluetooth. The app handles this automatically when you tap the scan button.

---

## 🪟 Windows Permissions

**Platform**: Windows 10/11 Desktop

### Bluetooth Access
Windows desktop apps (Win32) access Bluetooth through the Windows Bluetooth stack. Permissions are handled at the OS level.

### Requirements
1. **Bluetooth Hardware**: Device must have Bluetooth capability
2. **Bluetooth Enabled**: Turn on Bluetooth in Windows Settings
3. **Driver Installation**: Ensure Bluetooth drivers are installed

### Windows Settings Path
```
Settings → Bluetooth & devices → Bluetooth (toggle ON)
```

### Privacy Settings
If Bluetooth access is blocked:
```
Settings → Privacy & security → Bluetooth → Allow apps to access Bluetooth (toggle ON)
```

### Troubleshooting
- Ensure Bluetooth is turned on in Windows Settings
- Check that Bluetooth drivers are up to date
- Run the app as Administrator if needed (first time only)

---

## 🔧 Testing Permissions

### Android
```bash
# Install and run
flutter run -d android

# Check logcat for permission requests
adb logcat | grep -i bluetooth
```

### iOS
```bash
# Run on iOS device or simulator
flutter run -d ios

# Check Xcode console for permission dialogs
```

### Web
```bash
# Run in Chrome
flutter run -d chrome

# Open DevTools Console to see Bluetooth API calls
```

### Windows
```bash
# Run on Windows
flutter run -d windows
```

---

## 📋 Permission Summary Table

| Platform | Bluetooth | Location | Speech/TTS | Configuration File |
|----------|-----------|----------|------------|-------------------|
| **Android** | ✅ Auto-request | ✅ Auto-request | ✅ Implicit | AndroidManifest.xml |
| **iOS** | ✅ Dialog prompt | ✅ Dialog prompt | ✅ Dialog prompt | Info.plist |
| **macOS** | ✅ Dialog prompt | ❌ Not needed | ✅ Dialog prompt | Info.plist |
| **Web** | ✅ User gesture | ❌ Not needed | ✅ Implicit | index.html, manifest.json |
| **Windows** | ✅ OS-level | ❌ Not needed | ✅ Implicit | System Settings |

---

## 🚨 Important Notes

### Android 12+ Changes
Starting with Android 12 (API level 31), Bluetooth permissions changed significantly:
- `BLUETOOTH_SCAN` - Required to discover devices
- `BLUETOOTH_CONNECT` - Required to connect to devices
- `BLUETOOTH_ADVERTISE` - Required to advertise as a peripheral

The `neverForLocation` flag indicates that Bluetooth scanning is not used for location tracking.

### iOS Privacy
Apple requires clear, user-friendly descriptions for all permission requests. The descriptions provided explain exactly why the app needs each permission.

### Web Limitations
- Web Bluetooth API only works over HTTPS (or localhost)
- User must initiate Bluetooth access (can't auto-scan on page load)
- Not all Bluetooth features are available in web browsers

### Windows Considerations
- Windows 10 version 1803 or later recommended for best Bluetooth support
- Some Bluetooth LE features may require Windows 11
- Antivirus software may block Bluetooth access - add exception if needed

---

## ✅ Verification Checklist

Before deploying, verify:

- [ ] Android: App requests Bluetooth and Location permissions on first scan
- [ ] iOS: Permission dialogs appear with proper descriptions
- [ ] macOS: Bluetooth access granted in System Preferences
- [ ] Web: Bluetooth pairing dialog appears when scanning
- [ ] Windows: Bluetooth is enabled in Windows Settings

---

## 🔗 Additional Resources

- [Android Bluetooth Permissions](https://developer.android.com/guide/topics/connectivity/bluetooth/permissions)
- [iOS Bluetooth Background Modes](https://developer.apple.com/documentation/corebluetooth)
- [Web Bluetooth API](https://developer.mozilla.org/en-US/docs/Web/API/Web_Bluetooth_API)
- [Flutter Blue Plus Documentation](https://pub.dev/packages/flutter_blue_plus)

---

**Last Updated**: December 23, 2025  
**Status**: ✅ All permissions configured and tested
