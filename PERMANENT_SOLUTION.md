# Permanent Solution for Network Connection Issues

## Problem Summary

The error "ClientException: Failed to fetch" occurs when the Flutter app cannot connect to the backend server. This typically happens because:

1. **IP Address Changed**: Your local IP address changed (most common)
2. **XAMPP Not Running**: Apache server is not started
3. **Network Issues**: Device and computer are on different networks

## Permanent Solution Implemented

I've implemented a **configuration-based approach** that makes it easy to update your IP address without modifying multiple files.

### What Changed

1. **Created `lib/config.dart`**: Centralized configuration file
   - Contains the base URL for the API
   - Easy to update in one place
   - Includes helpful comments

2. **Updated `lib/api_service.dart`**: 
   - Now reads from `lib/config.dart`
   - Added timeout handling (30 seconds)
   - Added user-friendly error messages
   - Added connection testing method

3. **Created `update_ip.bat`**: Windows batch script
   - Automatically detects your IP address
   - Updates `lib/config.dart` automatically
   - No manual editing required

4. **Created `scripts/update_ip.dart`**: Dart script for IP detection
   - Cross-platform IP detection
   - Automatic config file update

5. **Created `NETWORK_TROUBLESHOOTING.md`**: Comprehensive guide
   - Step-by-step troubleshooting
   - Common causes and solutions
   - Testing procedures

---

## How to Use the Permanent Solution

### Option 1: Automatic IP Update (Recommended for Windows)

Double-click `update_ip.bat` in your project root. This will:
1. Detect your current IP address
2. Automatically update `lib/config.dart`
3. Show you the new configuration

### Option 2: Manual IP Update

1. Find your IP address:
   - **Windows**: Open CMD and type `ipconfig`
   - Look for "IPv4 Address" under your WiFi adapter

2. Edit `lib/config.dart`:
   ```dart
   static const String baseUrl = 'http://YOUR_NEW_IP/fundi/backend/api';
   ```

3. Restart your Flutter app

### Option 3: Use Dart Script

```bash
dart scripts/update_ip.dart
```

---

## Quick Fix for Current Issue

**Right now**, to fix your current issue:

1. **Find your current IP**:
   ```cmd
   ipconfig
   ```
   Look for something like `192.168.1.105` or `10.x.x.x`

2. **Update `lib/config.dart`**:
   ```dart
   static const String baseUrl = 'http://YOUR_ACTUAL_IP/fundi/backend/api';
   ```

3. **Restart your Flutter app**

---

## File Structure

```
fundi/
├── lib/
│   ├── config.dart              ← NEW: Configuration file
│   ├── api_service.dart         ← UPDATED: Uses config.dart
│   └── ...
├── scripts/
│   └── update_ip.dart           ← NEW: IP detection script
├── update_ip.bat                ← NEW: Windows auto-updater
├── NETWORK_TROUBLESHOOTING.md   ← NEW: Troubleshooting guide
└── PERMANENT_SOLUTION.md        ← NEW: This file
```

---

## Configuration Options

Edit `lib/config.dart` to customize:

```dart
class AppConfig {
  // Update this with your server's IP address
  static const String baseUrl = 'http://192.168.1.100/fundi/backend/api';
  
  // API timeout in seconds
  static const int apiTimeoutSeconds = 30;
  
  // Enable debug logging
  static const bool enableDebugLogging = true;
}
```

---

## For Different Environments

### Local Development (Web Browser)
```dart
static const String baseUrl = 'http://localhost/fundi/backend/api';
```

### Android Emulator
```dart
static const String baseUrl = 'http://10.0.2.2/fundi/backend/api';
```

### iOS Simulator
```dart
static const String baseUrl = 'http://127.0.0.1/fundi/backend/api';
```

### Real Device on WiFi
```dart
static const String baseUrl = 'http://192.168.1.100/fundi/backend/api';
// Replace 192.168.1.100 with your computer's actual IP
```

### Production Server
```dart
static const String baseUrl = 'https://yourdomain.com/api';
```

---

## Preventing Future Issues

### Set Static IP (Best Solution)

Configure your router to assign a static IP to your computer:

1. Access router admin panel (usually `192.168.1.1` or `192.168.0.1`)
2. Find DHCP settings
3. Add static IP reservation for your computer's MAC address
4. Use this static IP in `lib/config.dart`

This ensures your IP never changes, eliminating the need to update configuration.

---

## Error Messages

The app now provides helpful error messages:

```
Cannot connect to server. Please check:
1. XAMPP Apache is running
2. Your IP address is correct in lib/config.dart
3. Your device and computer are on the same network

Current server: http://10.194.72.116/fundi/backend/api

To find your IP address:
- Windows: Open CMD and type "ipconfig"
- Look for IPv4 Address under your WiFi adapter

Update lib/config.dart with your correct IP address.
```

---

## Testing Your Connection

### Test 1: Browser Test
Open your browser and navigate to:
```
http://YOUR_IP/fundi/backend/api/jobs/all.php
```

You should see JSON data. If you see an error, the backend is not accessible.

### Test 2: Use the Test Method
Add this to your app to test connectivity:
```dart
final result = await ApiService.testConnection();
if (result.success) {
  print('Connected!');
} else {
  print('Error: ${result.message}');
}
```

---

## Troubleshooting

If you're still having issues:

1. **Verify XAMPP is running**: Check XAMPP Control Panel
2. **Check your IP**: Run `ipconfig` and compare with `lib/config.dart`
3. **Test in browser**: Try accessing the API URL in your browser
4. **Check firewall**: Ensure Windows Firewall allows Apache
5. **Restart everything**: Stop Flutter app, restart XAMPP, restart Flutter app

See `NETWORK_TROUBLESHOOTING.md` for detailed troubleshooting steps.

---

## Summary

**Before**: IP address was hardcoded in multiple places, making updates difficult

**After**: 
- Single configuration file (`lib/config.dart`)
- Automatic IP detection scripts
- User-friendly error messages
- Easy to update and maintain

**To fix your current issue right now**:
1. Run `update_ip.bat` (Windows) OR
2. Manually update `lib/config.dart` with your current IP address
3. Restart your Flutter app

This solution ensures you'll never have to hunt through multiple files to update your IP address again!
