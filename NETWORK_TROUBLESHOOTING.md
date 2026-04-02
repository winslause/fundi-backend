# Network Troubleshooting Guide

## Problem: "Failed to fetch" Error

When you see this error:
```
ApiService.getAllJobs: Exception: ClientException: Failed to fetch,
uri=http://10.194.72.116/fundi/backend/api/jobs/all.php?limit=50&offset=0
```

This means the Flutter app cannot connect to your backend server.

---

## Quick Fix: Update Your IP Address

Your local IP address has likely changed. Follow these steps:

### Step 1: Find Your Current IP Address

**Windows:**
```cmd
ipconfig
```
Look for "IPv4 Address" under your WiFi adapter (usually starts with `192.168.` or `10.`)

**Mac/Linux:**
```bash
ifconfig | grep "inet "
```

### Step 2: Update the Configuration

Edit `lib/config.dart` and update the `baseUrl`:

```dart
static const String baseUrl = 'http://YOUR_NEW_IP/fundi/backend/api';
```

For example, if your new IP is `192.168.1.105`:
```dart
static const String baseUrl = 'http://192.168.1.105/fundi/backend/api';
```

### Step 3: Restart Your App

Stop and restart your Flutter app to apply the changes.

---

## Automatic IP Update (Recommended)

Run the IP updater script to automatically detect and update your IP:

```bash
dart scripts/update_ip.dart
```

This script will:
1. Detect your current local IP addresses
2. Automatically update `lib/config.dart`
3. Show you the new configuration

---

## Common Causes and Solutions

### 1. XAMPP Apache is Not Running

**Check:** Open XAMPP Control Panel and ensure Apache is running (green status)

**Solution:** Start Apache in XAMPP Control Panel

### 2. IP Address Changed

**Check:** Compare your current IP with the one in `lib/config.dart`

**Solution:** Update `lib/config.dart` with your new IP address

### 3. Device on Different Network

**Check:** Ensure your phone/emulator and computer are on the same WiFi network

**Solution:** Connect both devices to the same network

### 4. Firewall Blocking Connection

**Check:** Windows Firewall might be blocking XAMPP

**Solution:** 
- Open Windows Defender Firewall
- Click "Allow an app or feature through Windows Defender Firewall"
- Find "Apache HTTP Server" and ensure it's allowed on Private networks

### 5. Android Emulator Network Issue

**Check:** Android emulator uses a special IP to reach host machine

**Solution:** For Android emulator, use `http://10.0.2.2/fundi/backend/api` instead of your local IP

---

## Testing Your Connection

### Test 1: Browser Test

Open your browser and navigate to:
```
http://YOUR_IP/fundi/backend/api/jobs/all.php
```

You should see JSON data. If you see an error, the backend is not accessible.

### Test 2: Ping Test

From your phone/emulator, try to ping your computer:
```bash
ping YOUR_IP
```

If ping fails, there's a network connectivity issue.

### Test 3: XAMPP Status

Check XAMPP Control Panel:
- Apache should be running (green)
- MySQL should be running (green)
- No port conflicts (usually port 80 for HTTP)

---

## Configuration Options

### For Different Environments

Edit `lib/config.dart` to match your setup:

**Local Development (Web Browser):**
```dart
static const String baseUrl = 'http://localhost/fundi/backend/api';
```

**Android Emulator:**
```dart
static const String baseUrl = 'http://10.0.2.2/fundi/backend/api';
```

**iOS Simulator:**
```dart
static const String baseUrl = 'http://127.0.0.1/fundi/backend/api';
```

**Real Device on WiFi:**
```dart
static const String baseUrl = 'http://192.168.1.100/fundi/backend/api';
// Replace 192.168.1.100 with your computer's actual IP
```

**Production Server:**
```dart
static const String baseUrl = 'https://yourdomain.com/api';
```

---

## Permanent Solution

To avoid this issue in the future:

### Option 1: Set Static IP (Recommended)

Configure your router to assign a static IP to your computer:
1. Access your router's admin panel (usually `192.168.1.1` or `192.168.0.1`)
2. Find DHCP settings
3. Add a static IP reservation for your computer's MAC address
4. Use this static IP in `lib/config.dart`

### Option 2: Use Dynamic DNS

If you want to access your server from outside your local network:
1. Sign up for a free Dynamic DNS service (like No-IP or DuckDNS)
2. Configure your router to update the DNS automatically
3. Use the DNS name in `lib/config.dart`

### Option 3: Use the IP Updater Script

Run the script whenever your IP changes:
```bash
dart scripts/update_ip.dart
```

---

## Debug Information

The app now logs detailed information:

```
_headers: No session cookie (null or empty)
JobsPage: Loading jobs from API...
ApiService.getAllJobs: Calling http://10.194.72.116/fundi/backend/api/jobs/all.php?limit=50&offset=0
```

Check these logs to understand what's happening.

---

## Still Not Working?

1. **Verify XAMPP is running:** Check XAMPP Control Panel
2. **Check your IP:** Run `ipconfig` and compare with `lib/config.dart`
3. **Test in browser:** Try accessing the API URL in your browser
4. **Check firewall:** Ensure Windows Firewall allows Apache
5. **Restart everything:** Stop Flutter app, restart XAMPP, restart Flutter app

---

## Need Help?

If you're still having issues:
1. Check the error message carefully
2. Verify your IP address is correct
3. Ensure XAMPP Apache is running
4. Test the API URL in your browser
5. Make sure your device and computer are on the same network
