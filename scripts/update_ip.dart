#!/usr/bin/env dart
/// Script to automatically detect and update the local IP address
/// Run this script when your IP address changes
/// 
/// Usage: dart scripts/update_ip.dart

import 'dart:io';

void main() async {
  print('=== Fundi IP Address Updater ===\n');
  
  // Get current IP addresses
  final ips = await getLocalIPAddresses();
  
  if (ips.isEmpty) {
    print('❌ No local IP addresses found.');
    print('   Make sure you are connected to a network.\n');
    return;
  }
  
  print('📡 Detected local IP addresses:');
  for (int i = 0; i < ips.length; i++) {
    print('   ${i + 1}. ${ips[i]}');
  }
  print('');
  
  // Find the most likely IP (usually starts with 192.168. or 10.)
  String? selectedIP;
  for (final ip in ips) {
    if (ip.startsWith('192.168.') || ip.startsWith('10.')) {
      selectedIP = ip;
      break;
    }
  }
  
  if (selectedIP == null && ips.isNotEmpty) {
    selectedIP = ips.first;
  }
  
  if (selectedIP != null) {
    print('✅ Recommended IP address: $selectedIP\n');
    
    // Update config file
    await updateConfigFile(selectedIP);
    
    print('✅ Configuration updated successfully!');
    print('   New base URL: http://$selectedIP/fundi/backend/api\n');
    print('📝 Next steps:');
    print('   1. Make sure XAMPP Apache is running');
    print('   2. Restart your Flutter app');
    print('   3. The app will now use the new IP address\n');
  }
}

/// Get all local IP addresses
Future<List<String>> getLocalIPAddresses() async {
  final ips = <String>[];
  
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    
    for (final interface in interfaces) {
      for (final addr in interface.addresses) {
        if (!addr.isLoopback) {
          ips.add(addr.address);
        }
      }
    }
  } catch (e) {
    print('Error getting IP addresses: $e');
  }
  
  return ips;
}

/// Update the config file with the new IP address
Future<void> updateConfigFile(String newIP) async {
  final configFile = File('lib/config.dart');
  
  if (!await configFile.exists()) {
    print('❌ Config file not found: lib/config.dart');
    return;
  }
  
  String content = await configFile.readAsString();
  
  // Update the baseUrl
  final regex = RegExp(r"static const String baseUrl = 'http://[^/]+/fundi/backend/api';");
  final newBaseUrl = "static const String baseUrl = 'http://$newIP/fundi/backend/api';";
  
  if (regex.hasMatch(content)) {
    content = content.replaceFirst(regex, newBaseUrl);
    await configFile.writeAsString(content);
    print('   Updated: lib/config.dart');
  } else {
    print('   ⚠️  Could not find baseUrl in config file');
    print('   Please manually update lib/config.dart with:');
    print('   $newBaseUrl');
  }
}
