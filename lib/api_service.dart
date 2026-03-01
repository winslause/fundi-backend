import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

/// API Service for connecting to the PHP backend
/// Uses PHP Sessions for authentication
class ApiService {
  // Base URL for the API - update this to your server URL
  // For local development with XAMPP on Windows, use:
  //   - 'http://localhost/fundi/backend/api' for web browser
  //   - 'http://10.0.2.2/fundi/backend/api' for Android emulator (emulator connects to host machine)
  //   - 'http://127.0.0.1/fundi/backend/api' for iOS simulator
  // For real device on same network, use your computer's local IP (e.g., 'http://192.168.1.100/fundi/backend/api')
  static String baseUrl = 'http://localhost/fundi/backend/api';
  
  /// Update the base URL (useful for changing between localhost and network IP)
  static void setBaseUrl(String url) {
    baseUrl = url;
  }
  
  /// Cookie for session management
  static String? _sessionCookie;
  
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
      
      // Handle is_verified which might be int or bool
      bool isVerified = false;
      if (json['is_verified'] != null) {
        if (json['is_verified'] is bool) {
          isVerified = json['is_verified'];
        } else if (json['is_verified'] is int) {
          isVerified = json['is_verified'] == 1;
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
      
      return User(
        id: json['id']?.toString() ?? '',
        name: json['name'] ?? '',
        email: json['email'] ?? '',
        phone: json['phone'] ?? '',
        role: role,
        profileImage: json['profile_image'],
        location: json['location'],
        joinedAt: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
        isVerified: isVerified,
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
  
  // ==================== CLIENT API ====================
  
  /// Get client dashboard data
  static Future<ApiResponse> getClientDashboard() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/client/dashboard.php'),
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
          'action': 'update_status',
          'job_id': jobId,
          'status': status,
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
  
  /// Create category (admin)
  static Future<ApiResponse> createCategory({
    required String name,
    required String description,
    String? icon,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/admin/categories.php'),
        headers: _headers,
        body: jsonEncode({
          'action': 'create',
          'name': name,
          'description': description,
          if (icon != null) 'icon': icon,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Update category (admin)
  static Future<ApiResponse> updateCategory({
    required String categoryId,
    required String name,
    required String description,
    String? icon,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/admin/categories.php'),
        headers: _headers,
        body: jsonEncode({
          'action': 'update',
          'category_id': categoryId,
          'name': name,
          'description': description,
          if (icon != null) 'icon': icon,
        }),
      );
      return _handleResponse(response);
    } catch (e) {
      return ApiResponse(success: false, message: 'Network error: ${e.toString()}');
    }
  }
  
  /// Delete category (admin)
  static Future<ApiResponse> deleteCategory(String categoryId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/admin/categories.php?category_id=$categoryId'),
        headers: _headers,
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
  
  // ==================== HELPER METHODS ====================
  
  /// Handle HTTP response
  static ApiResponse _handleResponse(http.Response response) {
    // Extract session cookie from response headers and body
    _setSessionCookie(response);
    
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
      
      // Handle is_verified which might be int or bool
      bool isVerified = false;
      if (json['is_verified'] != null) {
        if (json['is_verified'] is bool) {
          isVerified = json['is_verified'];
        } else if (json['is_verified'] is int) {
          isVerified = json['is_verified'] == 1;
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
      
      return User(
        id: json['id']?.toString() ?? '',
        name: json['name'] ?? '',
        email: json['email'] ?? '',
        phone: json['phone'] ?? '',
        role: role,
        profileImage: json['profile_image'],
        location: json['location'],
        joinedAt: json['created_at'] != null 
            ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
            : DateTime.now(),
        isVerified: isVerified,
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
      // Handle is_verified and is_featured which might be int or bool
      bool isVerified = false;
      bool isFeatured = false;
      bool isAvailable = true;
      
      if (json['is_verified'] != null) {
        if (json['is_verified'] is bool) {
          isVerified = json['is_verified'];
        } else if (json['is_verified'] is int) {
          isVerified = json['is_verified'] == 1;
        }
      }
      
      if (json['is_featured'] != null) {
        if (json['is_featured'] is bool) {
          isFeatured = json['is_featured'];
        } else if (json['is_featured'] is int) {
          isFeatured = json['is_featured'] == 1;
        }
      }
      
      if (json['is_available'] != null) {
        if (json['is_available'] is bool) {
          isAvailable = json['is_available'];
        } else if (json['is_available'] is int) {
          isAvailable = json['is_available'] == 1;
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
      
      return Fundi(
        id: json['id']?.toString() ?? '',
        name: json['name'] ?? '',
        email: json['email'] ?? '',
        phone: json['phone'] ?? '',
        profileImage: json['profile_image'],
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
        skills: List<String>.from(json['skills'] ?? []),
        certifications: List<String>.from(json['certifications'] ?? []),
        hourlyRate: hourlyRate,
        jobsCompleted: json['jobs_completed'] ?? 0,
        earnings: earnings,
        isAvailable: isAvailable,
        languages: List<String>.from(json['languages'] ?? ['English']),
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
        requiredSkills: List<String>.from(json['required_skills'] ?? []),
        attachments: List<String>.from(json['attachments'] ?? []),
        isFeatured: json['is_featured'] ?? false,
        applicationsCount: json['applications_count'] ?? 0,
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
    return list.map((json) => Message(
      id: json['unique_id'] ?? json['id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      receiverId: json['receiver_id']?.toString() ?? '',
      content: json['content'] ?? '',
      timestamp: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
          : DateTime.now(),
      isRead: json['is_read'] ?? false,
      jobId: json['job_id']?.toString(),
    )).toList();
  }
  
  static List<AppNotification> _parseNotifications(List<dynamic> list) {
    return list.map((json) => AppNotification(
      id: json['unique_id'] ?? json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      title: json['title'] ?? '',
      body: json['body'] ?? '',
      timestamp: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
          : DateTime.now(),
      isRead: json['is_read'] ?? false,
      actionId: json['action_id'],
      actionType: json['action_type'],
    )).toList();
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
