import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'config.dart';

/// API Service for connecting to the PHP backend
/// Uses PHP Sessions for authentication
class ApiService {
  // Base URL for the API - loaded from config.dart
  // To change the base URL, edit lib/config.dart
  static String baseUrl = AppConfig.baseUrl;
  
  /// Update the base URL (useful for changing between localhost and network IP)
  static void setBaseUrl(String url) {
    baseUrl = url;
  }
  
  /// Cookie for session management
  static String? _sessionCookie;

  /// Helper to convert relative image paths to full URLs
  static String getFullImageUrl(String? imagePath) {
    if (imagePath == null || imagePath.isEmpty) return '';
    // If already a full URL (starts with http or https), return as-is
    if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
      return imagePath;
    }
    // If it's a relative path (starts with /), prepend the base URL
    if (imagePath.startsWith('/')) {
      // Extract base URL without the /api suffix
      String base = baseUrl;
      if (base.endsWith('/api')) {
        base = base.substring(0, base.length - 4);
      }
      return '$base$imagePath';
    }
    // Otherwise, assume it's a relative path and prepend base URL
    String base = baseUrl;
    if (base.endsWith('/api')) {
      base = base.substring(0, base.length - 4);
    }
    return '$base/$imagePath';
  }
  
  /// Current logged in user
  static User? _currentUser;
  static UserRole? _currentUserRole;
  
  /// Initialize session from SharedPreferences (call this on app startup)
  static Future<void> initSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Restore session cookie
      _sessionCookie = prefs.getString('session_cookie');
      debugPrint('initSession: Restored session cookie: ${_sessionCookie != null ? _sessionCookie!.substring(0, _sessionCookie!.length > 30 ? 30 : _sessionCookie!.length) + "..." : "null"}');
      
      // Restore user data
      final userJson = prefs.getString('current_user');
      if (userJson != null) {
        final userData = jsonDecode(userJson) as Map<String, dynamic>;
        _currentUser = _parseUserFromJson(userData);
        debugPrint('initSession: Restored user: ${_currentUser?.name}, role: ${_currentUserRole?.name}');
        
        // Restore user role
        final roleStr = prefs.getString('current_user_role');
        if (roleStr != null) {
          _currentUserRole = UserRole.values.firstWhere(
            (r) => r.name == roleStr,
            orElse: () => UserRole.client,
          );
        }
      } else {
        debugPrint('initSession: No user data found');
      }
    } catch (e) {
      debugPrint('initSession: Error: $e');
      // If error, clear any corrupted session data
      await clearSession();
    }
  }
  
  /// Save session to SharedPreferences
  static Future<void> _saveSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Save session cookie
      if (_sessionCookie != null) {
        await prefs.setString('session_cookie', _sessionCookie!);
        debugPrint('_saveSession: Saved cookie: ${_sessionCookie!.substring(0, _sessionCookie!.length > 30 ? 30 : _sessionCookie!.length)}...');
      } else {
        debugPrint('_saveSession: No cookie to save');
      }
      
      // Save user data
      if (_currentUser != null) {
        final userJson = {
          'id': _currentUser!.id,
          'name': _currentUser!.name,
          'email': _currentUser!.email,
          'phone': _currentUser!.phone,
          'role': _currentUser!.role.name,
          'profile_image': _currentUser!.profileImage,
          'location': _currentUser!.location,
          'created_at': _currentUser!.joinedAt.toIso8601String(),
          'is_verified': _currentUser!.isVerified,
          'rating': _currentUser!.rating,
          'review_count': _currentUser!.reviewCount,
        };
        await prefs.setString('current_user', jsonEncode(userJson));
        await prefs.setString('current_user_role', _currentUser!.role.name);
        debugPrint('_saveSession: Saved user: ${_currentUser!.name}, role: ${_currentUser!.role.name}');
      }
    } catch (e) {
      debugPrint('_saveSession: Error: $e');
      // Ignore save errors
    }
  }
  
  /// Get headers for requests (includes session cookie)
  static Map<String, String> get _headers {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    
    // Add session ID to both Cookie header and custom header
    if (_sessionCookie != null && _sessionCookie!.isNotEmpty) {
      // Use the raw session cookie value (may or may not have PHPSESSID= prefix)
      String cookieValue = _sessionCookie!;
      
      // If it doesn't have PHPSESSID= prefix, add it
      if (!cookieValue.contains('PHPSESSID=')) {
        cookieValue = 'PHPSESSID=$cookieValue';
      }
      
      headers['Cookie'] = cookieValue;
      
      // Extract just the session ID value (after PHPSESSID=)
      final sessionId = cookieValue.replaceFirst('PHPSESSID=', '').split(';').first.trim();
      headers['X-Session-Id'] = sessionId;
      
      debugPrint('_headers: Added session cookie: ${cookieValue.substring(0, cookieValue.length > 40 ? 40 : cookieValue.length)}...');
    } else {
      debugPrint('_headers: No session cookie (null or empty)');
    }
    
    return headers;
  }
  
  /// Set session cookie from response
  static void _setSessionCookie(http.Response response) {
    debugPrint('_setSessionCookie: Processing response');
    debugPrint('_setSessionCookie: Response headers: ${response.headers}');
    
    // First try to get from custom X-Session-Id header (most reliable for cross-origin)
    final sessionIdHeader = response.headers['x-session-id'];
    if (sessionIdHeader != null && sessionIdHeader.isNotEmpty) {
      _sessionCookie = 'PHPSESSID=$sessionIdHeader';
      debugPrint('_setSessionCookie: Set from X-Session-Id header: $_sessionCookie');
      return;
    }
    
    // Try to get from response headers (set-cookie)
    final setCookie = response.headers['set-cookie'];
    if (setCookie != null) {
      // Extract PHPSESSID from the cookie - handle both comma and semicolon separators
      final cookiePart = setCookie.split(';').first.trim();
      if (cookiePart.contains('PHPSESSID')) {
        _sessionCookie = cookiePart;
        debugPrint('_setSessionCookie: Set from header: $_sessionCookie');
      }
    }
    
    // Also try to get session_id from response body (for Flutter Web compatibility)
    // Only try if response body is not empty
    if (response.body.isNotEmpty) {
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['data'] != null && data['data']['session_id'] != null) {
          final sessionId = data['data']['session_id'] as String;
          if (sessionId.isNotEmpty) {
            _sessionCookie = 'PHPSESSID=$sessionId';
            debugPrint('_setSessionCookie: Set from body: $_sessionCookie');
          }
        }
      } catch (e) {
        debugPrint('_setSessionCookie: Error parsing body: $e');
      }
    } else {
      debugPrint('_setSessionCookie: Response body is empty, skipping body parsing');
    }
  }
  
  /// Check if user is logged in via session
  static bool get isLoggedIn => _currentUser != null;
  
  /// Get current user
  static User? get currentUser => _currentUser;
  
  /// Get current user role
  static UserRole? get currentUserRole => _currentUserRole;
  
  /// Clear session (logout)
  static Future<void> clearSession() async {
    _sessionCookie = null;
    _currentUser = null;
    _currentUserRole = null;
    
    // Clear from SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('session_cookie');
      await prefs.remove('current_user');
      await prefs.remove('current_user_role');
    } catch (e) {
      // Ignore errors
    }
  }
  
  /// Parse user from JSON (helper method)
  static User? _parseUserFromJson(Map<String, dynamic> json) {
    try {
      final role = UserRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => UserRole.client,
      );
      
      // Handle is_verified which might be int, bool, or String
      bool isVerified = false;
      if (json['is_verified'] != null) {
        if (json['is_verified'] is bool) {
          isVerified = json['is_verified'] as bool;
        } else if (json['is_verified'] is int) {
          isVerified = (json['is_verified'] as int) == 1;
        } else if (json['is_verified'] is String) {
          isVerified = json['is_verified'] == '1' || json['is_verified'].toLowerCase() == 'true';
        }
      }
      
      // Handle is_featured which might be int, bool, or String
      bool isFeatured = false;
      if (json['is_featured'] != null) {
        if (json['is_featured'] is bool) {
          isFeatured = json['is_featured'] as bool;
        } else if (json['is_featured'] is int) {
          isFeatured = (json['is_featured'] as int) == 1;
        } else if (json['is_featured'] is String) {
          isFeatured = json['is_featured'] == '1' || json['is_featured'].toLowerCase() == 'true';
        }
      }
      
      // Handle rating which might be String, double, int, or null
      double rating = 0.0;
      if (json['rating'] != null) {
        if (json['rating'] is double) {
          rating = json['rating'] as double;
        } else if (json['rating'] is int) {
          rating = (json['rating'] as int).toDouble();
        } else if (json['rating'] is String) {
          rating = double.tryParse(json['rating'] as String) ?? 0.0;
        }
      }
      
      return User(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        role: role,
        profileImage: getFullImageUrl(json['profile_image']?.toString()),
        location: json['location']?.toString(),
        joinedAt: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
            : DateTime.now(),
        isVerified: isVerified,
        isFeatured: isFeatured,
        rating: rating,
        reviewCount: json['review_count'] ?? 0,
      );
    } catch (e) {
      return null;
    }
  }
  
  // ==================== AUTH API ====================
  
  /// Sign up a new user
  static Future<ApiResponse> signup({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String role,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/signup.php'),
        headers: _headers,
        body: jsonEncode({
          'name': name,
          'email': email,
          'phone': phone,
          'password': password,
          'role': role,
        }),
      );
      
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  /// Login user
  static Future<ApiResponse> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login.php'),
        headers: _headers,
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );
      
      // Debug: Log the raw response to see what's being sent
      debugPrint('Login: Response status: ${response.statusCode}');
      debugPrint('Login: Response headers: ${response.headers}');
      debugPrint('Login: Response body: ${response.body}');
      
      // Store session cookie - try multiple methods
      _setSessionCookie(response);
      
      // Also try to get session_id from response body - this is the most reliable for Flutter Web
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['data'] != null && data['data']['session_id'] != null) {
          final sessionId = data['data']['session_id'] as String;
          if (sessionId.isNotEmpty) {
            // Always set/update the session cookie from response body
            _sessionCookie = 'PHPSESSID=$sessionId';
            debugPrint('Login: Set session from body: $_sessionCookie');
          }
        }
      } catch (e) {
        debugPrint('Login: Error parsing response body: $e');
      }
      
      final result = _handleResponse(response);
      
      // Update current user and save session - do this even if result is success
      if (result.success) {
        _currentUser = result.getUser();
        _currentUserRole = _currentUser?.role;
        
        // Ensure session is saved with the correct cookie
        await _saveSession();
        debugPrint('Login: Session saved with cookie: ${_sessionCookie ?? "null"}');
      }
      
      return result;
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  /// Logout user
  static Future<ApiResponse> logout() async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/logout.php'),
        headers: _headers,
      );
      
      // Clear session
      await clearSession();
      
      return _handleResponse(response);
    } catch (e) {
      // Even on error, clear local session
      await clearSession();
      return ApiResponse(
        success: true,
        message: 'Logged out',
      );
    }
  }
  
  /// Check if user is logged in (via session)
  static Future<ApiResponse> checkSession() async {
    try {
      final uri = Uri.parse('$baseUrl/auth/check_session.php');
      debugPrint('checkSession: Sending request to $uri');
      debugPrint('checkSession: Cookie header: ${_sessionCookie ?? "null"}');
      
      final response = await http.get(uri, headers: _headers);
      
      debugPrint('checkSession: Response status: ${response.statusCode}');
      debugPrint('checkSession: Response body: ${response.body}');
      
      // Extract session cookie
      _setSessionCookie(response);
      
      // Also try to get session_id from response body
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['data'] != null && data['data']['session_id'] != null && _sessionCookie == null) {
          final sessionId = data['data']['session_id'] as String;
          if (sessionId.isNotEmpty) {
            _sessionCookie = 'PHPSESSID=$sessionId';
            debugPrint('checkSession: Set session from body: $_sessionCookie');
          }
        }
      } catch (e) {
        // Ignore JSON parsing errors
      }
      
      final result = _handleResponse(response);
      
      debugPrint('checkSession: Parsed result - success: ${result.success}, message: ${result.message}');
      debugPrint('checkSession: Parsed result - data: ${result.data}');
      
      if (result.success && result.data?['logged_in'] == true) {
        _currentUser = result.getUser();
        _currentUserRole = _currentUser?.role;
        // Save session when user is loaded
        await _saveSession();
        debugPrint('checkSession: User logged in - ${_currentUser?.name}, role: ${_currentUserRole?.name}, cookie: ${_sessionCookie?.substring(0, _sessionCookie!.length > 30 ? 30 : _sessionCookie!.length)}...');
      } else {
        // Don't clear _currentUser here - preserve local session
        // This prevents logging out when server session expires but local data exists
        debugPrint('checkSession: User not logged in on server, preserving local session');
      }
      
      return result;
    } catch (e) {
      debugPrint('checkSession: Exception: $e');
      // Don't clear session on network error - preserve local data
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  // ==================== FUNDIS API ====================
  
  /// Get list of fundis
  static Future<ApiResponse> getFundis({
    String? category,
    String? search,
    bool? featured,
    bool? available,
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (category != null) queryParams['category'] = category;
      if (search != null) queryParams['search'] = search;
      if (featured != null) queryParams['featured'] = featured.toString();
      if (available != null) queryParams['available'] = available.toString();
      queryParams['limit'] = limit.toString();
      queryParams['offset'] = offset.toString();
      
      final uri = Uri.parse('$baseUrl/fundi/list.php').replace(queryParameters: queryParams);
      
      final response = await http.get(uri, headers: _headers);
      
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  /// Get fundi dashboard data
  static Future<ApiResponse> getFundiDashboard() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/fundi/dashboard.php'),
        headers: _headers,
      );
      
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  // ==================== SKILLS API ====================

  /// Get all available skills (master list) - public, no auth required
  static Future<ApiResponse> getAllSkills() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/skills.php'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }

  /// Get all categories (public - no auth required)
  static Future<ApiResponse> getCategories() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/categories.php'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }

  /// Get fundi's current skills
  static Future<ApiResponse> getMySkills() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/fundi/skills.php?action=my_skills'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  /// Add new skill to master list (requires authentication)
  static Future<ApiResponse> addSkill(String skillName, {String? category}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/skills.php'),
        headers: _headers,
        body: jsonEncode({
          'name': skillName,
          if (category != null) 'category': category,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  /// Update fundi's skills
  static Future<ApiResponse> updateMySkills(List<String> skills) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/fundi/skills.php'),
        headers: _headers,
        body: jsonEncode({
          'skills': skills,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  // ==================== CLIENT API ====================
  
  /// Get client dashboard data
  static Future<ApiResponse> getClientDashboard() async {
    try {
      final uri = Uri.parse('$baseUrl/client/dashboard.php');
      debugPrint('ApiService.getClientDashboard: Calling $uri');
      
      final response = await http.get(
        uri,
        headers: _headers,
      );
      
      debugPrint('ApiService.getClientDashboard: Response status: ${response.statusCode}');
      debugPrint('ApiService.getClientDashboard: Response body: ${response.body}');
      
      return _handleResponse(response);
    } catch (e) {
      debugPrint('ApiService.getClientDashboard: Exception: $e');
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  // ==================== MESSAGES API ====================
  
  /// Send a message
  static Future<ApiResponse> sendMessage({
    required String receiverId,
    required String content,
    String? jobId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/messages/send.php'),
        headers: _headers,
        body: jsonEncode({
          'receiver_id': receiverId,
          'content': content,
          if (jobId != null) 'job_id': jobId,
        }),
      );
      
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  // ==================== AUTH API ====================
  
  /// Request password reset
  static Future<ApiResponse> forgotPassword({
    required String email,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/forgot_password.php'),
        headers: _headers,
        body: jsonEncode({
          'email': email,
        }),
      );
      
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  /// Reset password with token
  static Future<ApiResponse> resetPassword({
    required String token,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/reset_password.php'),
        headers: _headers,
        body: jsonEncode({
          'token': token,
          'password': password,
        }),
      );
      
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Network error: ${e.toString()}',
      );
    }
  }
  
  // ==================== USER STATUS API ====================
  
  /// Update online status
  static Future<ApiResponse> updateOnlineStatus(bool isOnline) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/user/status.php'),
        headers: _headers,
        body: jsonEncode({'is_online': isOnline}),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get online status for users
  static Future<ApiResponse> getOnlineStatus(List<String> userIds) async {
    try {
      final uri = Uri.parse('$baseUrl/user/status.php').replace(
        queryParameters: {'user_ids': userIds.join(',')},
      );
      final response = await http.get(uri, headers: _headers);
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  // ==================== MESSAGES API ====================  
  
  /// Get conversations
  static Future<ApiResponse> getConversations() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/messages/conversations.php'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get messages with a specific user
  static Future<ApiResponse> getMessages(String userId) async {
    try {
      final uri = Uri.parse('$baseUrl/messages/get.php').replace(
        queryParameters: {'user_id': userId},
      );
      final response = await http.get(uri, headers: _headers);
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get other user info from messages response
  static User? getOtherUserFromMessages(dynamic data) {
    if (data == null || data['other_user'] == null) return null;
    final otherUserData = data['other_user'];
    return _parseUserFromJson(otherUserData);
  }
  
  // ==================== QUOTATIONS API ====================
  
  /// Submit a quotation for an accepted job
  static Future<ApiResponse> submitQuotation({
    required String jobId,
    required double amount,
    required String description,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/messages/quotations.php'),
        headers: _headers,
        body: jsonEncode({
          'job_id': jobId,
          'amount': amount,
          'description': description,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get quotations for a specific job (for client)
  static Future<ApiResponse> getJobQuotations(String jobId) async {
    try {
      final uri = Uri.parse('$baseUrl/messages/quotations.php').replace(
        queryParameters: {'action': 'job', 'job_id': jobId},
      );
      final response = await http.get(uri, headers: _headers);
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get quotations submitted by current fundi
  static Future<ApiResponse> getMyQuotations() async {
    try {
      final uri = Uri.parse('$baseUrl/messages/quotations.php').replace(
        queryParameters: {'action': 'my_quotations'},
      );
      final response = await http.get(uri, headers: _headers);
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Accept a quotation (client)
  static Future<ApiResponse> acceptQuotation(String quotationId) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/messages/quotations.php'),
        headers: _headers,
        body: jsonEncode({
          'quotation_id': quotationId,
          'action': 'accept',
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Reject a quotation (client)
  static Future<ApiResponse> rejectQuotation(String quotationId) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/messages/quotations.php'),
        headers: _headers,
        body: jsonEncode({
          'quotation_id': quotationId,
          'action': 'reject',
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  // ==================== ADMIN API ====================
  
  /// Get admin dashboard data
  static Future<ApiResponse> getAdminDashboard() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/admin/dashboard.php'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get all users (admin)
  static Future<ApiResponse> getAdminUsers({
    String? role,
    String? status,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (role != null) queryParams['role'] = role;
      if (status != null) queryParams['status'] = status;
      if (search != null) queryParams['search'] = search;
      queryParams['limit'] = limit.toString();
      queryParams['offset'] = offset.toString();
      
      final uri = Uri.parse('$baseUrl/admin/users.php').replace(queryParameters: queryParams);
      debugPrint('getAdminUsers: Sending request to $uri');
      debugPrint('getAdminUsers: Cookie header: ${_sessionCookie ?? "null"}');
      final response = await http.get(uri, headers: _headers);
      debugPrint('getAdminUsers: Response status: ${response.statusCode}');
      debugPrint('getAdminUsers: Response body: ${response.body}');
      return _handleResponse(response);
    } catch (e) {
      debugPrint('getAdminUsers: Exception: $e');
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Update user status (admin)
  static Future<ApiResponse> updateUserStatus({
    required String userId,
    required String status,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/admin/users.php'),
        headers: _headers,
        body: jsonEncode({
          'action': 'update_status',
          'user_id': userId,
          'status': status,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Delete user (admin)
  static Future<ApiResponse> deleteUser(String userId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/admin/users.php?user_id=$userId'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get all jobs (admin)
  static Future<ApiResponse> getAdminJobs({
    String? status,
    String? category,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (status != null) queryParams['status'] = status;
      if (category != null) queryParams['category'] = category;
      if (search != null) queryParams['search'] = search;
      queryParams['limit'] = limit.toString();
      queryParams['offset'] = offset.toString();
      
      final uri = Uri.parse('$baseUrl/admin/jobs.php').replace(queryParameters: queryParams);
      final response = await http.get(uri, headers: _headers);
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Update job status (admin)
  static Future<ApiResponse> updateJobStatus({
    required String jobId,
    required String status,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/admin/jobs.php'),
        headers: _headers,
        body: jsonEncode({
          'action': 'update',
          'job_id': jobId,
          'status': status,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Update job featured status (admin)
  static Future<ApiResponse> updateJobFeatured({
    required String jobId,
    required bool isFeatured,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/admin/jobs.php'),
        headers: _headers,
        body: jsonEncode({
          'job_id': jobId,
          'is_featured': isFeatured ? 1 : 0,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Update user featured status (admin)
  static Future<ApiResponse> updateUserFeatured({
    required String userId,
    required bool isFeatured,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/admin/users.php'),
        headers: _headers,
        body: jsonEncode({
          'user_id': userId,
          'is_featured': isFeatured ? 1 : 0,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Delete job (admin)
  static Future<ApiResponse> deleteJob(String jobId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/admin/jobs.php?job_id=$jobId'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get all categories (admin)
  static Future<ApiResponse> getAdminCategories() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/admin/categories.php'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Create category (admin) - with optional image upload
  static Future<ApiResponse> createCategory({
    required String name,
    required String description,
    String? icon, // Can be file path for image upload
  }) async {
    try {
      // Check if icon is a file path (for image upload)
      if (icon != null && (icon.startsWith('/') || icon.startsWith('C:') || icon.startsWith('D:'))) {
        // Upload with image file
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('$baseUrl/admin/categories.php'),
        );
        request.headers.addAll(_headers);
        request.fields['name'] = name;
        request.fields['description'] = description;
        request.files.add(await http.MultipartFile.fromPath('icon_image', icon));
        
        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);
        return _handleResponse(response);
      } else {
        // Send as JSON (for emoji icons)
        final response = await http.post(
          Uri.parse('$baseUrl/admin/categories.php'),
          headers: _headers,
          body: jsonEncode({
            'name': name,
            'description': description,
            if (icon != null) 'icon': icon,
          }),
        );
        return _handleResponse(response);
      }
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Update category (admin) - with optional image upload
  static Future<ApiResponse> updateCategory({
    required String categoryId,
    required String name,
    required String description,
    String? icon, // Can be file path for image upload
  }) async {
    try {
      // Check if icon is a file path (for image upload)
      if (icon != null && (icon.startsWith('/') || icon.startsWith('C:') || icon.startsWith('D:'))) {
        // Upload with image file
        final request = http.MultipartRequest(
          'PUT',
          Uri.parse('$baseUrl/admin/categories.php'),
        );
        request.headers.addAll(_headers);
        request.fields['category_id'] = categoryId;
        request.fields['name'] = name;
        request.fields['description'] = description;
        request.files.add(await http.MultipartFile.fromPath('icon_image', icon));
        
        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);
        return _handleResponse(response);
      } else {
        // Send as JSON (for emoji icons or URLs)
        final response = await http.put(
          Uri.parse('$baseUrl/admin/categories.php'),
          headers: _headers,
          body: jsonEncode({
            'category_id': categoryId,
            'name': name,
            'description': description,
            if (icon != null) 'icon': icon,
          }),
        );
        return _handleResponse(response);
      }
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Delete category (admin)
  static Future<ApiResponse> deleteCategory(String categoryId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/admin/categories.php'),
        headers: _headers,
        body: jsonEncode({
          'category_id': categoryId,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Update user profile
  static Future<ApiResponse> updateProfile({
    required String email,
    required String name,
    required String phone,
    String? location,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/user/profile.php'),
        headers: _headers,
        body: jsonEncode({
          'email': email,
          'name': name,
          'phone': phone,
          if (location != null) 'location': location,
        }),
      );
      
      final result = _handleResponse(response);
      
      // Update local user if successful and save session
      if (result.success && _currentUser != null) {
        _currentUser = _currentUser!.copyWith(
          name: name,
          email: email,
          phone: phone,
          location: location,
        );
        await _saveSession();
      }
      
      return result;
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Convert XFile to base64 string (for Flutter Web)
  static Future<String?> _convertXFileToBase64(String imagePath) async {
    try {
      // For web, we need to read the file as bytes and convert to base64
      if (kIsWeb) {
        // For web, we can't directly read the file path
        // Return the path itself - we'll handle it differently
        return null;
      } else {
        // For native, read the file
        final file = File(imagePath);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          return base64Encode(bytes);
        }
      }
    } catch (e) {
      debugPrint('_convertXFileToBase64 error: $e');
    }
    return null;
  }

  /// Update profile picture
  static Future<ApiResponse> updateProfilePicture(String imagePath) async {
    try {
      // Use multipart for native platforms
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/user/profile.php'),
      );
      request.headers.addAll(_headers);
      
      // Check if file exists and use multipart upload
      if (!kIsWeb) {
        // Native platform - use multipart file
        request.files.add(await http.MultipartFile.fromPath('profile_image', imagePath));
        
        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);
        
        final result = _handleResponse(response);
        
        // Update local user if successful - convert to full URL
        if (result.success && result.data?['profile_image'] != null && _currentUser != null) {
          _currentUser = _currentUser!.copyWith(
            profileImage: getFullImageUrl(result.data['profile_image']),
          );
          await _saveSession();
        }
        
        return result;
      } else {
        // For web, we need to send base64 encoded image
        // Since we can't directly read the blob URL in Dart,
        // we'll send the path as-is and let the user know
        // Note: In production, you'd use html.file_input to read the file
        return ApiResponse(
          success: false,
          message: 'Please use the mobile app for profile picture upload.',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Post a new job (client)
  static Future<ApiResponse> postJob({
    required String title,
    required String description,
    required String categoryId,
    required double budget,
    required String location,
    List<String>? requiredSkills,
    List<String>? imagePaths,
    String? videoPath, // Optional video path
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/client/jobs.php');
      
      // Check if we have images or video to upload
      if ((imagePaths != null && imagePaths.isNotEmpty) || (videoPath != null && videoPath.isNotEmpty)) {
        // Check if running on web
        if (kIsWeb) {
          // For web, we need to send images as base64
          // Read images and convert to base64
          List<String> imagesBase64 = [];
          if (imagePaths != null && videoPath == null) {
            // Note: In Flutter Web, we can't read files directly from paths
            // For now, send job without images on web
            // The user would need to use the mobile app for images
            debugPrint('Web platform: Cannot upload images directly. Use mobile app.');
          }
          
          // Send with base64 images if we have them, otherwise send without
          if (imagesBase64.isNotEmpty) {
            final response = await http.post(
              uri,
              headers: _headers,
              body: jsonEncode({
                'title': title,
                'description': description,
                'category_id': categoryId,
                'budget': budget,
                'location': location,
                if (requiredSkills != null) 'required_skills': requiredSkills,
                'images_base64': imagesBase64,
              }),
            );
            return _handleResponse(response);
          } else {
            // No base64 images, send without
            final response = await http.post(
              uri,
              headers: _headers,
              body: jsonEncode({
                'title': title,
                'description': description,
                'category_id': categoryId,
                'budget': budget,
                'location': location,
                if (requiredSkills != null) 'required_skills': requiredSkills,
              }),
            );
            return _handleResponse(response);
          }
        } else {
          // Use multipart request for native platforms
          final request = http.MultipartRequest('POST', uri);
          request.headers.addAll(_headers);
          request.fields['title'] = title;
          request.fields['description'] = description;
          request.fields['category_id'] = categoryId;
          request.fields['budget'] = budget.toString();
          request.fields['location'] = location;
          if (requiredSkills != null) {
            request.fields['required_skills'] = jsonEncode(requiredSkills);
          }
          
          // Add up to 3 images (only if no video)
          if (imagePaths != null && videoPath == null) {
            for (int i = 0; i < imagePaths.length && i < 3; i++) {
              request.files.add(await http.MultipartFile.fromPath('image_$i', imagePaths[i]));
            }
          }
          
          // Add video (only if no images)
          if (videoPath != null && videoPath.isNotEmpty && (imagePaths == null || imagePaths.isEmpty)) {
            request.files.add(await http.MultipartFile.fromPath('video', videoPath));
          }
          
          final streamedResponse = await request.send();
          final response = await http.Response.fromStream(streamedResponse);
          return _handleResponse(response);
        }
      } else {
        // Use regular JSON request for jobs without images
        final response = await http.post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'title': title,
            'description': description,
            'category_id': categoryId,
            'budget': budget,
            'location': location,
            if (requiredSkills != null) 'required_skills': requiredSkills,
          }),
        );
        return _handleResponse(response);
      }
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }

  /// Check if running on web platform
  static bool get isWebPlatform => kIsWeb;
  
  /// Apply for a job (fundi)
  static Future<ApiResponse> applyForJob({
    required String jobId,
    required double proposedBid,
    required String coverLetter,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fundi/apply.php'),
        headers: _headers,
        body: jsonEncode({
          'job_id': jobId,
          'proposed_bid': proposedBid,
          'cover_letter': coverLetter,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Accept application (client)
  static Future<ApiResponse> acceptApplication(String applicationId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/client/applications.php'),
        headers: _headers,
        body: jsonEncode({
          'action': 'accept',
          'application_id': applicationId,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Mark job as complete (fundi)
  static Future<ApiResponse> markJobComplete(String jobId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fundi/jobs.php'),
        headers: _headers,
        body: jsonEncode({
          'action': 'complete',
          'job_id': jobId,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Submit review
  static Future<ApiResponse> submitReview({
    required String jobId,
    required String toUserId,
    required double rating,
    String? comment,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/user/review.php'),
        headers: _headers,
        body: jsonEncode({
          'job_id': jobId,
          'to_user_id': toUserId,
          'rating': rating,
          if (comment != null) 'comment': comment,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  // ==================== HOMEPAGE API ====================
  
  /// Get homepage data (featured fundis and jobs)
  static Future<ApiResponse> getHomepageData() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/homepage/data.php'),
        headers: _headers,
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get all open jobs (public endpoint - no auth required)
  static Future<ApiResponse> getAllJobs({
    String? category,
    String? search,
    double? minBudget,
    double? maxBudget,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (category != null) queryParams['category'] = category;
      if (search != null) queryParams['search'] = search;
      if (minBudget != null) queryParams['min_budget'] = minBudget.toString();
      if (maxBudget != null) queryParams['max_budget'] = maxBudget.toString();
      queryParams['limit'] = limit.toString();
      queryParams['offset'] = offset.toString();
      
      final uri = Uri.parse('$baseUrl/jobs/all.php').replace(queryParameters: queryParams);
      debugPrint('ApiService.getAllJobs: Calling $uri');
      
      final response = await http.get(uri, headers: _headers).timeout(
        Duration(seconds: AppConfig.apiTimeoutSeconds),
        onTimeout: () {
          debugPrint('ApiService.getAllJobs: Request timed out after ${AppConfig.apiTimeoutSeconds} seconds');
          throw Exception('Connection timed out. Please check if the server is running.');
        },
      );
      debugPrint('ApiService.getAllJobs: Response status: ${response.statusCode}');
      debugPrint('ApiService.getAllJobs: Response body: ${response.body}');
      return _handleResponse(response);
    } catch (e) {
      debugPrint('ApiService.getAllJobs: Exception: $e');
      String errorMessage = _getNetworkErrorMessage(e);
      return ApiResponse(success: false, message: errorMessage);
    }
  }
  
  // ==================== CONTACT API ====================
  
  /// Submit contact form
  static Future<ApiResponse> submitContact({
    required String name,
    required String email,
    String? phone,
    String? subject,
    required String message,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/contact/submit.php'),
        headers: _headers,
        body: jsonEncode({
          'name': name,
          'email': email,
          if (phone != null) 'phone': phone,
          if (subject != null) 'subject': subject,
          'message': message,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  // ==================== LOCATION API ====================
  
  /// Update user's location
  static Future<ApiResponse> updateLocation({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/user/location.php'),
        headers: _headers,
        body: jsonEncode({
          'latitude': latitude,
          'longitude': longitude,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Get nearby users (fundis for clients, clients for fundis)
  static Future<ApiResponse> getNearbyUsers({double radius = 10}) async {
    try {
      final uri = Uri.parse('$baseUrl/user/location.php').replace(
        queryParameters: {'radius': radius.toString()},
      );
      final response = await http.get(uri, headers: _headers);
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  // ==================== HELPER METHODS ====================
  
  /// Get user-friendly error message for network errors
  static String _getNetworkErrorMessage(dynamic error) {
    final errorString = error.toString().toLowerCase();
    
    if (errorString.contains('failed to fetch') || errorString.contains('connection refused')) {
      return 'Cannot connect to server. Please check:\n'
          '1. XAMPP Apache is running\n'
          '2. Your IP address is correct in lib/config.dart\n'
          '3. Your device and computer are on the same network\n\n'
          'Current server: $baseUrl\n\n'
          'To find your IP address:\n'
          '- Windows: Open CMD and type "ipconfig"\n'
          '- Look for IPv4 Address under your WiFi adapter\n\n'
          'Update lib/config.dart with your correct IP address.';
    } else if (errorString.contains('timed out') || errorString.contains('timeout')) {
      return 'Connection timed out. The server is not responding.\n'
          'Please check:\n'
          '1. XAMPP Apache is running\n'
          '2. Your computer is not in sleep mode\n'
          '3. Your network connection is stable';
    } else if (errorString.contains('network is unreachable')) {
      return 'Network is unreachable. Please check:\n'
          '1. Your device is connected to WiFi\n'
          '2. Your computer and device are on the same network';
    } else if (errorString.contains('no route to host')) {
      return 'Cannot reach the server. Please check:\n'
          '1. The IP address in lib/config.dart is correct\n'
          '2. Your computer is on the same network as your device';
    }
    
    return 'Network error: ${error.toString()}';
  }
  
  /// Test connection to the server
  static Future<ApiResponse> testConnection() async {
    try {
      debugPrint('ApiService.testConnection: Testing connection to $baseUrl');
      final uri = Uri.parse('$baseUrl/jobs/all.php?limit=1');
      
      final response = await http.get(uri, headers: _headers).timeout(
        Duration(seconds: 10),
        onTimeout: () {
          throw Exception('Connection timed out');
        },
      );
      
      debugPrint('ApiService.testConnection: Success - Status ${response.statusCode}');
      return ApiResponse(
        success: true,
        message: 'Connection successful! Server is reachable.',
      );
    } catch (e) {
      debugPrint('ApiService.testConnection: Failed - $e');
      return ApiResponse(
        success: false,
        message: _getNetworkErrorMessage(e),
      );
    }
  }
  
  /// Handle HTTP response
  static ApiResponse _handleResponse(http.Response response) {
    // Extract session cookie from response headers and body
    _setSessionCookie(response);
    
    // Check if response body is empty
    if (response.body.isEmpty) {
      debugPrint('_handleResponse: Response body is empty');
      return ApiResponse(
        success: false,
        message: 'Server returned an empty response. Please try again.',
      );
    }
    
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      
      // Also try to get session_id from response data for Flutter Web
      if (data['data'] != null && data['data']['session_id'] != null && _sessionCookie == null) {
        final sessionId = data['data']['session_id'] as String;
        if (sessionId.isNotEmpty) {
          _sessionCookie = 'PHPSESSID=$sessionId';
          debugPrint('Set session from response body: $_sessionCookie');
        }
      }
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(
          success: data['success'] ?? true,
          message: data['message'] ?? 'Success',
          data: data['data'],
        );
      } else {
        return ApiResponse(
          success: false,
          message: data['message'] ?? 'Request failed',
          data: data['data'],
        );
      }
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Invalid response: ${e.toString()}',
      );
    }
  }
}

/// API Response wrapper
class ApiResponse {
  // Helper to safely convert any numeric value to double
  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed != null) return parsed;
      // Try parsing as int first, then convert
      final intParsed = int.tryParse(value);
      if (intParsed != null) return intParsed.toDouble();
    }
    return 0.0;
  }
  
  // Helper to safely convert any numeric value to int
  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null) return parsed;
      // Try parsing as double first, then convert
      final doubleParsed = double.tryParse(value);
      if (doubleParsed != null) return doubleParsed.toInt();
    }
    return 0;
  }

  final bool success;
  final String message;
  final dynamic data;
  
  ApiResponse({
    required this.success,
    required this.message,
    this.data,
  });
  
  /// Get user data from response
  User? getUser() {
    if (data == null || data['user'] == null) return null;
    return _parseUser(data['user']);
  }
  
  /// Get token from response
  String? getToken() {
    return data?['token'];
  }
  
  /// Parse user from JSON
  static User? _parseUser(Map<String, dynamic> json) {
    try {
      final role = UserRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => UserRole.client,
      );
      
      // Handle is_verified which might be int, bool, or String
      bool isVerified = false;
      if (json['is_verified'] != null) {
        if (json['is_verified'] is bool) {
          isVerified = json['is_verified'] as bool;
        } else if (json['is_verified'] is int) {
          isVerified = (json['is_verified'] as int) == 1;
        } else if (json['is_verified'] is String) {
          isVerified = json['is_verified'] == '1' || json['is_verified'].toLowerCase() == 'true';
        }
      }
      
      // Handle is_featured which might be int, bool, or String
      bool isFeatured = false;
      if (json['is_featured'] != null) {
        if (json['is_featured'] is bool) {
          isFeatured = json['is_featured'] as bool;
        } else if (json['is_featured'] is int) {
          isFeatured = (json['is_featured'] as int) == 1;
        } else if (json['is_featured'] is String) {
          isFeatured = json['is_featured'] == '1' || json['is_featured'].toLowerCase() == 'true';
        }
      }
      
      // Handle rating which might be String, double, int, or null
      double rating = 0.0;
      if (json['rating'] != null) {
        if (json['rating'] is double) {
          rating = json['rating'] as double;
        } else if (json['rating'] is int) {
          rating = (json['rating'] as int).toDouble();
        } else if (json['rating'] is String) {
          rating = double.tryParse(json['rating'] as String) ?? 0.0;
        }
      }
      
      return User(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        role: role,
        profileImage: ApiService.getFullImageUrl(json['profile_image']?.toString()),
        location: json['location']?.toString(),
        joinedAt: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
            : DateTime.now(),
        isVerified: isVerified,
        isFeatured: isFeatured,
        rating: rating,
        reviewCount: json['review_count'] ?? 0,
      );
    } catch (e) {
      return null;
    }
  }
  
  /// Parse fundi from JSON
  static Fundi? parseFundi(Map<String, dynamic> json) {
    try {
      // Handle is_verified, is_featured, is_available which might be int, bool, or String
      bool isVerified = false;
      bool isFeatured = false;
      bool isAvailable = true;
      
      if (json['is_verified'] != null) {
        if (json['is_verified'] is bool) {
          isVerified = json['is_verified'] as bool;
        } else if (json['is_verified'] is int) {
          isVerified = (json['is_verified'] as int) == 1;
        } else if (json['is_verified'] is String) {
          isVerified = json['is_verified'] == '1' || json['is_verified'].toLowerCase() == 'true';
        }
      }
      
      if (json['is_featured'] != null) {
        if (json['is_featured'] is bool) {
          isFeatured = json['is_featured'] as bool;
        } else if (json['is_featured'] is int) {
          isFeatured = (json['is_featured'] as int) == 1;
        } else if (json['is_featured'] is String) {
          isFeatured = json['is_featured'] == '1' || json['is_featured'].toLowerCase() == 'true';
        }
      }
      
      if (json['is_available'] != null) {
        if (json['is_available'] is bool) {
          isAvailable = json['is_available'] as bool;
        } else if (json['is_available'] is int) {
          isAvailable = (json['is_available'] as int) == 1;
        } else if (json['is_available'] is String) {
          isAvailable = json['is_available'] == '1' || json['is_available'].toLowerCase() == 'true';
        }
      }
      
      // Handle rating which might be String, double, int, or null
      double rating = 0.0;
      if (json['rating'] != null) {
        if (json['rating'] is double) {
          rating = json['rating'];
        } else if (json['rating'] is int) {
          rating = (json['rating'] as int).toDouble();
        } else if (json['rating'] is String) {
          rating = double.tryParse(json['rating']) ?? 0.0;
        }
      }
      
      // Handle hourly_rate which might be String, double, int, or null
      double hourlyRate = 0.0;
      if (json['hourly_rate'] != null) {
        if (json['hourly_rate'] is double) {
          hourlyRate = json['hourly_rate'];
        } else if (json['hourly_rate'] is int) {
          hourlyRate = (json['hourly_rate'] as int).toDouble();
        } else if (json['hourly_rate'] is String) {
          hourlyRate = double.tryParse(json['hourly_rate']) ?? 0.0;
        }
      }
      
      // Handle earnings which might be String, double, int, or null
      double earnings = 0.0;
      if (json['earnings'] != null) {
        if (json['earnings'] is double) {
          earnings = json['earnings'];
        } else if (json['earnings'] is int) {
          earnings = (json['earnings'] as int).toDouble();
        } else if (json['earnings'] is String) {
          earnings = double.tryParse(json['earnings']) ?? 0.0;
        }
      }
      
      // Handle skills - could be List, String (JSON encoded), or null
      List<String> skills = [];
      if (json['skills'] != null) {
        if (json['skills'] is List) {
          skills = List<String>.from(json['skills']);
        } else if (json['skills'] is String) {
          // Try to parse JSON string
          try {
            final parsed = jsonDecode(json['skills']) as List<dynamic>;
            skills = parsed.map((e) => e.toString()).toList();
          } catch (e) {
            // If parsing fails, treat as single skill
            skills = [json['skills']];
          }
        }
      }
      
      // Handle certifications - could be List, String (JSON encoded), or null
      List<String> certifications = [];
      if (json['certifications'] != null) {
        if (json['certifications'] is List) {
          certifications = List<String>.from(json['certifications']);
        } else if (json['certifications'] is String) {
          try {
            final parsed = jsonDecode(json['certifications']) as List<dynamic>;
            certifications = parsed.map((e) => e.toString()).toList();
          } catch (e) {
            certifications = [json['certifications']];
          }
        }
      }
      
      // Handle languages - could be List, String (JSON encoded), or null
      List<String> languages = ['English'];
      if (json['languages'] != null) {
        if (json['languages'] is List) {
          languages = List<String>.from(json['languages']);
        } else if (json['languages'] is String) {
          try {
            final parsed = jsonDecode(json['languages']) as List<dynamic>;
            languages = parsed.map((e) => e.toString()).toList();
          } catch (e) {
            languages = [json['languages']];
          }
        }
      }
      
      return Fundi(
        id: json['id']?.toString() ?? '',
        name: json['name'] ?? '',
        email: json['email'] ?? '',
        phone: json['phone'] ?? '',
        profileImage: ApiService.getFullImageUrl(json['profile_image']),
        location: json['location'],
        joinedAt: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
        isVerified: isVerified,
        isFeatured: isFeatured,
        rating: rating,
        reviewCount: json['review_count'] ?? 0,
        title: json['title'] ?? '',
        bio: json['bio'] ?? '',
        skills: skills,
        certifications: certifications,
        hourlyRate: hourlyRate,
        jobsCompleted: json['jobs_completed'] ?? 0,
        earnings: earnings,
        isAvailable: isAvailable,
        languages: languages,
      );
    } catch (e) {
      return null;
    }
  }
}

/// Dashboard data model (API response)
class ApiFundiDashboard {
  final List<Job> availableJobs;
  final List<JobApplication> myApplications;
  final List<Job> myJobs;
  final List<Message> messages;
  final List<AppNotification> notifications;
  final List<Review> reviews;
  final DashboardStats stats;
  
  ApiFundiDashboard({
    required this.availableJobs,
    required this.myApplications,
    required this.myJobs,
    required this.messages,
    required this.notifications,
    required this.reviews,
    required this.stats,
  });
  
  factory ApiFundiDashboard.fromJson(Map<String, dynamic> json) {
    return ApiFundiDashboard(
      availableJobs: _parseJobs(json['available_jobs'] ?? []),
      myApplications: _parseApplications(json['my_applications'] ?? []),
      myJobs: _parseJobs(json['my_jobs'] ?? []),
      messages: _parseMessages(json['messages'] ?? []),
      notifications: _parseNotifications(json['notifications'] ?? []),
      reviews: _parseReviews(json['reviews'] ?? []),
      stats: DashboardStats.fromJson(json['stats'] ?? {}),
    );
  }
  
  static List<Job> _parseJobs(List<dynamic> list) {
    return list.map((json) {
      // Handle budget which might be String, double, int, or null
      double budget = 0.0;
      if (json['budget'] != null) {
        if (json['budget'] is double) {
          budget = json['budget'];
        } else if (json['budget'] is int) {
          budget = (json['budget'] as int).toDouble();
        } else if (json['budget'] is String) {
          budget = double.tryParse(json['budget']) ?? 0.0;
        }
      }
      
      // Handle requiredSkills - could be List, String (JSON encoded), or null
      List<String> requiredSkills = [];
      if (json['required_skills'] != null) {
        if (json['required_skills'] is List) {
          requiredSkills = List<String>.from(json['required_skills']);
        } else if (json['required_skills'] is String) {
          try {
            final parsed = jsonDecode(json['required_skills']) as List<dynamic>;
            requiredSkills = parsed.map((e) => e.toString()).toList();
          } catch (e) {
            requiredSkills = [json['required_skills']];
          }
        }
      }
      
      // Handle attachments - could be List, String (JSON encoded), or null
      List<String> attachments = [];
      if (json['attachments'] != null) {
        if (json['attachments'] is List) {
          attachments = List<String>.from(json['attachments']);
        } else if (json['attachments'] is String) {
          try {
            final parsed = jsonDecode(json['attachments']) as List<dynamic>;
            attachments = parsed.map((e) => e.toString()).toList();
          } catch (e) {
            attachments = [json['attachments']];
          }
        }
      }
      
      // Handle is_featured which might be int, bool, or null
      bool isFeatured = false;
      if (json['is_featured'] != null) {
        if (json['is_featured'] is bool) {
          isFeatured = json['is_featured'] as bool;
        } else if (json['is_featured'] is int) {
          isFeatured = (json['is_featured'] as int) == 1;
        } else if (json['is_featured'] is String) {
          isFeatured = json['is_featured'] == '1' || json['is_featured'].toLowerCase() == 'true';
        }
      }
      
      return Job(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        title: json['title'] ?? '',
        description: json['description'] ?? '',
        categoryId: json['category_id']?.toString() ?? '',
        clientId: json['client_id']?.toString() ?? '',
        assignedFundiId: json['assigned_fundi_id']?.toString(),
        budget: budget,
        location: json['location'] ?? '',
        postedAt: json['posted_at'] != null 
            ? DateTime.tryParse(json['posted_at']) ?? DateTime.now()
            : DateTime.now(),
        deadline: json['deadline'] != null 
            ? DateTime.tryParse(json['deadline']) 
            : null,
        status: _parseJobStatus(json['status']),
        requiredSkills: requiredSkills,
        attachments: attachments,
        isFeatured: isFeatured,
        applicationsCount: json['applications_count'] ?? 0,
        clientName: json['client_name'],
        clientImage: json['client_image'] != null ? ApiService.getFullImageUrl(json['client_image']) : null,
        clientRating: json['client_rating'] != null ? (json['client_rating'] is double ? json['client_rating'] : double.tryParse(json['client_rating'].toString()) ?? 0.0) : null,
        clientReviewCount: json['client_review_count'] != null ? (json['client_review_count'] is int ? json['client_review_count'] : int.tryParse(json['client_review_count'].toString()) ?? 0) : null,
      );
    }).toList();
  }
  
  static JobStatus _parseJobStatus(String? status) {
    switch (status) {
      case 'open':
        return JobStatus.open;
      case 'in_progress':
        return JobStatus.inProgress;
      case 'completed':
        return JobStatus.completed;
      case 'cancelled':
        return JobStatus.cancelled;
      default:
        return JobStatus.open;
    }
  }
  
  static List<JobApplication> _parseApplications(List<dynamic> list) {
    return list.map((json) {
      // Handle proposed_bid which might be String, double, int, or null
      double proposedBid = 0.0;
      if (json['proposed_bid'] != null) {
        if (json['proposed_bid'] is double) {
          proposedBid = json['proposed_bid'];
        } else if (json['proposed_bid'] is int) {
          proposedBid = (json['proposed_bid'] as int).toDouble();
        } else if (json['proposed_bid'] is String) {
          proposedBid = double.tryParse(json['proposed_bid']) ?? 0.0;
        }
      }
      
      return JobApplication(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        jobId: json['job_unique_id'] ?? json['job_id']?.toString() ?? '',
        fundiId: json['fundi_id']?.toString() ?? '',
        proposedBid: proposedBid,
        coverLetter: json['cover_letter'] ?? '',
        appliedAt: json['applied_at'] != null 
            ? DateTime.tryParse(json['applied_at']) ?? DateTime.now()
            : DateTime.now(),
        status: _parseApplicationStatus(json['status']),
      );
    }).toList();
  }
  
  static ApplicationStatus _parseApplicationStatus(String? status) {
    switch (status) {
      case 'pending':
        return ApplicationStatus.pending;
      case 'accepted':
        return ApplicationStatus.accepted;
      case 'rejected':
        return ApplicationStatus.rejected;
      case 'withdrawn':
        return ApplicationStatus.withdrawn;
      default:
        return ApplicationStatus.pending;
    }
  }
  
  static List<Message> _parseMessages(List<dynamic> list) {
    return list.map((json) {
      // Handle is_read which might be int, bool, or null
      bool isRead = false;
      if (json['is_read'] != null) {
        if (json['is_read'] is bool) {
          isRead = json['is_read'] as bool;
        } else if (json['is_read'] is int) {
          isRead = (json['is_read'] as int) == 1;
        } else if (json['is_read'] is String) {
          isRead = json['is_read'] == '1' || json['is_read'].toLowerCase() == 'true';
        }
      }
      
      return Message(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        senderId: json['sender_id']?.toString() ?? '',
        receiverId: json['receiver_id']?.toString() ?? '',
        content: json['content'] ?? '',
        timestamp: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
        isRead: isRead,
        jobId: json['job_id']?.toString(),
        otherUserId: json['other_user_id']?.toString(),
        otherUserName: json['other_user_name']?.toString(),
        otherUserImage: json['other_user_image']?.toString(),
        otherUserRole: json['other_user_role']?.toString(),
      );
    }).toList();
  }
  
  static List<AppNotification> _parseNotifications(List<dynamic> list) {
    return list.map((json) {
      // Handle is_read which might be int, bool, or null
      bool isRead = false;
      if (json['is_read'] != null) {
        if (json['is_read'] is bool) {
          isRead = json['is_read'] as bool;
        } else if (json['is_read'] is int) {
          isRead = (json['is_read'] as int) == 1;
        } else if (json['is_read'] is String) {
          isRead = json['is_read'] == '1' || json['is_read'].toLowerCase() == 'true';
        }
      }
      
      return AppNotification(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        userId: json['user_id']?.toString() ?? '',
        title: json['title'] ?? '',
        body: json['body'] ?? '',
        timestamp: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
        isRead: isRead,
        actionId: json['action_id'],
        actionType: json['action_type'],
      );
    }).toList();
  }
  
  static List<Review> _parseReviews(List<dynamic> list) {
    return list.map((json) {
      // Handle rating which might be String, double, int, or null
      double rating = 0.0;
      if (json['rating'] != null) {
        if (json['rating'] is double) {
          rating = json['rating'];
        } else if (json['rating'] is int) {
          rating = (json['rating'] as int).toDouble();
        } else if (json['rating'] is String) {
          rating = double.tryParse(json['rating']) ?? 0.0;
        }
      }
      
      return Review(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        jobId: json['job_id']?.toString() ?? '',
        fromUserId: json['from_user_id']?.toString() ?? '',
        toUserId: json['to_user_id']?.toString() ?? '',
        rating: rating,
        comment: json['comment'] ?? '',
        createdAt: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
      );
    }).toList();
  }
}

/// Dashboard statistics
class DashboardStats {
  final int availableJobsCount;
  final int pendingApplications;
  final int activeJobs;
  final int completedJobs;
  final double totalEarnings;
  final double rating;
  final int reviewCount;
  final int jobsCompleted;
  
  DashboardStats({
    required this.availableJobsCount,
    required this.pendingApplications,
    required this.activeJobs,
    required this.completedJobs,
    required this.totalEarnings,
    required this.rating,
    required this.reviewCount,
    required this.jobsCompleted,
  });
  
  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    // Handle totalEarnings which might be String, double, int, or null
    double totalEarnings = 0.0;
    if (json['total_earnings'] != null) {
      if (json['total_earnings'] is double) {
        totalEarnings = json['total_earnings'];
      } else if (json['total_earnings'] is int) {
        totalEarnings = (json['total_earnings'] as int).toDouble();
      } else if (json['total_earnings'] is String) {
        totalEarnings = double.tryParse(json['total_earnings']) ?? 0.0;
      }
    }
    
    // Handle rating which might be String, double, int, or null
    double rating = 0.0;
    if (json['rating'] != null) {
      if (json['rating'] is double) {
        rating = json['rating'];
      } else if (json['rating'] is int) {
        rating = (json['rating'] as int).toDouble();
      } else if (json['rating'] is String) {
        rating = double.tryParse(json['rating']) ?? 0.0;
      }
    }
    
    return DashboardStats(
      availableJobsCount: json['available_jobs_count'] ?? 0,
      pendingApplications: json['pending_applications'] ?? 0,
      activeJobs: json['active_jobs'] ?? 0,
      completedJobs: json['completed_jobs'] ?? 0,
      totalEarnings: totalEarnings,
      rating: rating,
      reviewCount: json['review_count'] ?? 0,
      jobsCompleted: json['jobs_completed'] ?? 0,
    );
  }
}

/// Client Dashboard data model (API response)
class ApiClientDashboard {
  final List<Job> myJobs;
  final List<JobApplication> receivedApplications;
  final List<Message> messages;
  final List<AppNotification> notifications;
  final List<Review> reviewsGiven;
  final ClientDashboardStats stats;
  
  ApiClientDashboard({
    required this.myJobs,
    required this.receivedApplications,
    required this.messages,
    required this.notifications,
    required this.reviewsGiven,
    required this.stats,
  });
  
  factory ApiClientDashboard.fromJson(Map<String, dynamic> json) {
    return ApiClientDashboard(
      myJobs: _parseClientJobs(json['my_jobs'] ?? []),
      receivedApplications: _parseClientApplications(json['received_applications'] ?? []),
      messages: _parseMessages(json['messages'] ?? []),
      notifications: _parseNotifications(json['notifications'] ?? []),
      reviewsGiven: _parseReviews(json['reviews_given'] ?? []),
      stats: ClientDashboardStats.fromJson(json['stats'] ?? {}),
    );
  }
  
  static List<Job> _parseClientJobs(List<dynamic> list) {
    return list.map((json) {
      double budget = 0.0;
      if (json['budget'] != null) {
        if (json['budget'] is double) {
          budget = json['budget'];
        } else if (json['budget'] is int) {
          budget = (json['budget'] as int).toDouble();
        } else if (json['budget'] is String) {
          budget = double.tryParse(json['budget']) ?? 0.0;
        }
      }
      
      List<String> requiredSkills = [];
      if (json['required_skills'] != null) {
        if (json['required_skills'] is List) {
          requiredSkills = List<String>.from(json['required_skills']);
        } else if (json['required_skills'] is String) {
          try {
            final parsed = jsonDecode(json['required_skills']) as List<dynamic>;
            requiredSkills = parsed.map((e) => e.toString()).toList();
          } catch (e) {
            requiredSkills = [json['required_skills']];
          }
        }
      }
      
      List<String> attachments = [];
      if (json['attachments'] != null) {
        if (json['attachments'] is List) {
          attachments = List<String>.from(json['attachments']);
        } else if (json['attachments'] is String) {
          try {
            final parsed = jsonDecode(json['attachments']) as List<dynamic>;
            attachments = parsed.map((e) => e.toString()).toList();
          } catch (e) {
            attachments = [json['attachments']];
          }
        }
      }
      
      return Job(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        title: json['title'] ?? '',
        description: json['description'] ?? '',
        categoryId: json['category_id']?.toString() ?? '',
        clientId: json['client_id']?.toString() ?? '',
        assignedFundiId: json['assigned_fundi_id']?.toString(),
        budget: budget,
        location: json['location'] ?? '',
        postedAt: json['posted_at'] != null 
            ? DateTime.tryParse(json['posted_at']) ?? DateTime.now()
            : DateTime.now(),
        deadline: json['deadline'] != null 
            ? DateTime.tryParse(json['deadline']) 
            : null,
        status: _parseJobStatus(json['status']),
        requiredSkills: requiredSkills,
        attachments: attachments,
        isFeatured: json['is_featured'] ?? false,
        applicationsCount: json['applications_count'] ?? 0,
      );
    }).toList();
  }
  
  static List<JobApplication> _parseClientApplications(List<dynamic> list) {
    return list.map((json) {
      double proposedBid = 0.0;
      if (json['proposed_bid'] != null) {
        if (json['proposed_bid'] is double) {
          proposedBid = json['proposed_bid'];
        } else if (json['proposed_bid'] is int) {
          proposedBid = (json['proposed_bid'] as int).toDouble();
        } else if (json['proposed_bid'] is String) {
          proposedBid = double.tryParse(json['proposed_bid']) ?? 0.0;
        }
      }
      
      return JobApplication(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        jobId: json['job_id']?.toString() ?? '',
        fundiId: json['fundi_id']?.toString() ?? '',
        proposedBid: proposedBid,
        coverLetter: json['cover_letter'] ?? '',
        appliedAt: json['applied_at'] != null 
            ? DateTime.tryParse(json['applied_at']) ?? DateTime.now()
            : DateTime.now(),
        status: _parseApplicationStatus(json['status']),
      );
    }).toList();
  }
  
  static JobStatus _parseJobStatus(String? status) {
    switch (status) {
      case 'open':
        return JobStatus.open;
      case 'in_progress':
        return JobStatus.inProgress;
      case 'completed':
        return JobStatus.completed;
      case 'cancelled':
        return JobStatus.cancelled;
      default:
        return JobStatus.open;
    }
  }
  
  static ApplicationStatus _parseApplicationStatus(String? status) {
    switch (status) {
      case 'pending':
        return ApplicationStatus.pending;
      case 'accepted':
        return ApplicationStatus.accepted;
      case 'rejected':
        return ApplicationStatus.rejected;
      case 'withdrawn':
        return ApplicationStatus.withdrawn;
      default:
        return ApplicationStatus.pending;
    }
  }
  
  static List<Message> _parseMessages(List<dynamic> list) {
    return list.map((json) {
      bool isRead = false;
      if (json['is_read'] != null) {
        if (json['is_read'] is bool) {
          isRead = json['is_read'] as bool;
        } else if (json['is_read'] is int) {
          isRead = (json['is_read'] as int) == 1;
        } else if (json['is_read'] is String) {
          isRead = json['is_read'] == '1' || json['is_read'].toLowerCase() == 'true';
        }
      }
      
      return Message(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        senderId: json['sender_id']?.toString() ?? '',
        receiverId: json['receiver_id']?.toString() ?? '',
        content: json['content'] ?? '',
        timestamp: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
        isRead: isRead,
        jobId: json['job_id']?.toString(),
        otherUserId: json['other_user_id']?.toString(),
        otherUserName: json['other_user_name']?.toString(),
        otherUserImage: json['other_user_image']?.toString(),
        otherUserRole: json['other_user_role']?.toString(),
      );
    }).toList();
  }
  
  static List<AppNotification> _parseNotifications(List<dynamic> list) {
    return list.map((json) {
      bool isRead = false;
      if (json['is_read'] != null) {
        if (json['is_read'] is bool) {
          isRead = json['is_read'] as bool;
        } else if (json['is_read'] is int) {
          isRead = (json['is_read'] as int) == 1;
        } else if (json['is_read'] is String) {
          isRead = json['is_read'] == '1' || json['is_read'].toLowerCase() == 'true';
        }
      }
      
      return AppNotification(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        userId: json['user_id']?.toString() ?? '',
        title: json['title'] ?? '',
        body: json['body'] ?? '',
        timestamp: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
        isRead: isRead,
        actionId: json['action_id'],
        actionType: json['action_type'],
      );
    }).toList();
  }
  
  static List<Review> _parseReviews(List<dynamic> list) {
    return list.map((json) {
      double rating = 0.0;
      if (json['rating'] != null) {
        if (json['rating'] is double) {
          rating = json['rating'];
        } else if (json['rating'] is int) {
          rating = (json['rating'] as int).toDouble();
        } else if (json['rating'] is String) {
          rating = double.tryParse(json['rating']) ?? 0.0;
        }
      }
      
      return Review(
        id: json['unique_id'] ?? json['id']?.toString() ?? '',
        jobId: json['job_id']?.toString() ?? '',
        fromUserId: json['from_user_id']?.toString() ?? '',
        toUserId: json['to_user_id']?.toString() ?? '',
        rating: rating,
        comment: json['comment'] ?? '',
        createdAt: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
      );
    }).toList();
  }
}

/// Client Dashboard statistics
class ClientDashboardStats {
  final int activeJobs;
  final int completedJobs;
  final double totalSpent;
  final int pendingApplications;
  final int jobsPosted;
  final int reviewsGiven;
  
  ClientDashboardStats({
    required this.activeJobs,
    required this.completedJobs,
    required this.totalSpent,
    required this.pendingApplications,
    required this.jobsPosted,
    required this.reviewsGiven,
  });
  
  factory ClientDashboardStats.fromJson(Map<String, dynamic> json) {
    double totalSpent = 0.0;
    if (json['total_spent'] != null) {
      if (json['total_spent'] is double) {
        totalSpent = json['total_spent'];
      } else if (json['total_spent'] is int) {
        totalSpent = (json['total_spent'] as int).toDouble();
      } else if (json['total_spent'] is String) {
        totalSpent = double.tryParse(json['total_spent']) ?? 0.0;
      }
    }
    
    return ClientDashboardStats(
      activeJobs: json['active_jobs'] ?? 0,
      completedJobs: json['completed_jobs'] ?? 0,
      totalSpent: totalSpent,
      pendingApplications: json['pending_applications'] ?? 0,
      jobsPosted: json['jobs_posted'] ?? 0,
      reviewsGiven: json['reviews_given'] ?? 0,
    );
  }
}
