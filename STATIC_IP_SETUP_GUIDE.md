# Static IP Address Setup Guide

## What is a Static IP?

A static IP address is a fixed, unchanging IP address assigned to your computer. Unlike dynamic IPs (which change every time you reconnect to the network), a static IP stays the same forever.

## Why Use Static IP?

✅ **IP never changes** - No more updating configuration files  
✅ **Works offline** - No internet required for local development  
✅ **Free** - No additional costs  
✅ **Reliable** - Same address every time  
✅ **Professional** - Consistent setup for development  

---

## Step-by-Step Setup Instructions

### Step 1: Find Your Current Network Information

Open Command Prompt (CMD) and run:

```cmd
ipconfig /all
```

Look for your WiFi adapter and note down:
- **IPv4 Address**: `10.216.33.116` (your current IP)
- **Subnet Mask**: Usually `255.255.255.0`
- **Default Gateway**: Usually `10.216.33.1` or `192.168.1.1`
- **DNS Servers**: Usually `8.8.8.8` and `8.8.4.4` (Google DNS)

### Step 2: Choose Your Static IP

Pick an IP address that's:
- In the same range as your current IP (e.g., `10.216.33.xxx`)
- Not already used by another device
- Easy to remember (e.g., `10.216.33.100`)

**Recommended**: `10.216.33.100`

### Step 3: Configure Windows for Static IP

#### Method 1: Using Settings (Windows 10/11)

1. Open **Settings** → **Network & Internet** → **WiFi**
2. Click on your connected network
3. Click **Edit** under "IP assignment"
4. Change from "Automatic (DHCP)" to **Manual**
5. Toggle **IPv4** to On
6. Enter:
   - **IP address**: `10.216.33.100`
   - **Subnet mask**: `255.255.255.0`
   - **Gateway**: `10.216.33.1` (your default gateway)
   - **Preferred DNS**: `8.8.8.8`
   - **Alternate DNS**: `8.8.4.4`
7. Click **Save**

#### Method 2: Using Control Panel (All Windows)

1. Open **Control Panel** → **Network and Sharing Center**
2. Click **Change adapter settings**
3. Right-click your **WiFi** connection → **Properties**
4. Select **Internet Protocol Version 4 (TCP/IPv4)** → **Properties**
5. Select **Use the following IP address**
6. Enter:
   - **IP address**: `10.216.33.100`
   - **Subnet mask**: `255.255.255.0`
   - **Default gateway**: `10.216.33.1`
7. Select **Use the following DNS server addresses**
8. Enter:
   - **Preferred DNS server**: `8.8.8.8`
   - **Alternate DNS server**: `8.8.4.4`
9. Click **OK** → **Close**

### Step 4: Verify the Change

Open Command Prompt and run:

```cmd
ipconfig
```

You should now see:
```
IPv4 Address. . . . . . . . . . . : 10.216.33.100
```

### Step 5: Test Connectivity

```cmd
ping 10.216.33.1
ping 8.8.8.8
ping google.com
```

All three should succeed.

### Step 6: Update Flutter Configuration

Update `lib/config.dart`:

```dart
static const String baseUrl = 'http://10.216.33.100/fundi/backend/api';
```

### Step 7: Restart Everything

1. Restart your computer
2. Restart XAMPP
3. Restart your Flutter app

---

## Troubleshooting

### Problem: Can't connect to internet after setting static IP

**Solution**: 
- Double-check your gateway address
- Make sure DNS servers are correct (8.8.8.8, 8.8.4.4)
- Verify subnet mask is 255.255.255.0

### Problem: IP conflict (another device has same IP)

**Solution**:
- Choose a different IP address (e.g., 10.216.33.101)
- Make sure no other device is using your chosen IP

### Problem: Can't access XAMPP after setting static IP

**Solution**:
- Verify XAMPP Apache is running
- Check Windows Firewall allows Apache
- Test with `http://localhost/fundi/backend/api` first

### Problem: Router doesn't support static IP

**Solution**:
- Use DHCP reservation instead (see below)
- Or use local hostname (Option 3)

---

## Alternative: DHCP Reservation (Router-Based)

If you prefer to configure static IP at the router level:

### Step 1: Access Router Admin Panel

1. Open browser
2. Go to `http://192.168.1.1` or `http://10.216.33.1`
3. Login (usually admin/admin or admin/password)

### Step 2: Find DHCP Settings

Look for:
- **DHCP Reservation**
- **Static DHCP**
- **Address Reservation**
- **IP Reservation**

### Step 3: Add Reservation

1. Find your computer's MAC address:
   ```cmd
   getmac
   ```
   Look for Physical Address (e.g., `00-1A-2B-3C-4D-5E`)

2. Add reservation:
   - **MAC Address**: Your computer's MAC
   - **IP Address**: `10.216.33.100`
   - **Device Name**: Your computer name

3. Save and restart router

### Step 4: Update Flutter Configuration

Update `lib/config.dart`:

```dart
static const String baseUrl = 'http://10.216.33.100/fundi/backend/api';
```

---

## Quick Reference

| Item | Value |
|------|-------|
| Static IP | `10.216.33.100` |
| Subnet Mask | `255.255.255.0` |
| Gateway | `10.216.33.1` |
| DNS Primary | `8.8.8.8` |
| DNS Secondary | `8.8.4.4` |

---

## Benefits After Setup

✅ **Never update IP again** - It's fixed forever  
✅ **No more scripts** - No need for auto-updaters  
✅ **Reliable development** - Same address every time  
✅ **Professional setup** - Consistent environment  
✅ **Works offline** - No internet required  

---

## Next Steps

1. Follow the setup instructions above
2. Update `lib/config.dart` with your static IP
3. Restart your computer and XAMPP
4. Test your Flutter app
5. Enjoy never worrying about IP changes again!

---

## Need Help?

If you encounter issues:
1. Double-check all settings match your network
2. Verify gateway and DNS are correct
3. Test connectivity with ping commands
4. Check Windows Firewall settings
5. Ensure XAMPP Apache is running
