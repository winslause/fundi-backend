/// Application Configuration
/// This file contains configurable settings for the app
class AppConfig {
  /// Base URL for the API
  /// Update this to match your server's IP address or domain
  /// 
  /// For local development with XAMPP:
  ///   - Web browser: 'http://localhost/fundi/backend/api'
  ///   - Android emulator: 'http://10.0.2.2/fundi/backend/api'
  ///   - iOS simulator: 'http://127.0.0.1/fundi/backend/api'
  ///   - Real device on WiFi: Use your computer's local IP (e.g., 'http://192.168.1.100/fundi/backend/api')
  /// 
  /// For production:
  ///   - Use your domain: 'https://yourdomain.com/api'
  /// 
  /// To find your computer's local IP:
  ///   - Windows: Open CMD and type 'ipconfig'
  ///   - Look for 'IPv4 Address' under your WiFi adapter
  // Static IP Address - Configure your computer to use this fixed IP
  // See STATIC_IP_SETUP_GUIDE.md for complete setup instructions
  static const String baseUrl = 'http://localhost/fundi/backend/api';
  
  /// API timeout in seconds
  static const int apiTimeoutSeconds = 30;
  
  /// App version
  static const String appVersion = '1.0.0';
  
  /// App name
  static const String appName = 'Fundi';
  
  /// Enable debug logging
  static const bool enableDebugLogging = true;
  
  /// Maximum image upload size in bytes (5MB)
  static const int maxImageUploadSize = 5 * 1024 * 1024;
  
  /// Maximum video upload size in bytes (50MB)
  static const int maxVideoUploadSize = 50 * 1024 * 1024;
}





