<?php
/**
 * API Helper Functions
 * Fundi Marketplace Backend
 */

// Enable CORS
function enableCORS() {
    // Get the origin header if present
    $origin = $_SERVER['HTTP_ORIGIN'] ?? '*';
    
    // For Flutter Web, we need to allow the specific origin or use a list of allowed origins
    // For development, we allow localhost origins with any port
    // Also allow local network IPs (e.g., 192.168.x.x)
    $allowedOrigins = [
        'http://localhost',
        'http://localhost:8080',
        'http://localhost:5000',
        'http://localhost:50761',
        'http://localhost:55531',
        'http://localhost:60765',
        'http://127.0.0.1',
        'http://127.0.0.1:8080',
        'http://127.0.0.1:5000',
        'http://127.0.0.1:50761',
        'http://127.0.0.1:55531',
        'http://127.0.0.1:60765',
    ];
    
    // Extract host from origin
    $host = parse_url($origin, PHP_URL_HOST);
    
    // Allow any local network IP (192.168.x.x, 10.x.x.x, 172.16-31.x.x)
    if (preg_match('/^(192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[0-1])\.)/', $host)) {
        $allowedOrigins[] = $origin;
    }
    
    // For development, allow all origins from localhost and local network
    header("Access-Control-Allow-Origin: *");
    
    header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS");
    header("Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With, X-Session-Id, Accept, Origin");
    header("Access-Control-Allow-Credentials: true");
    header("Access-Control-Max-Age: 86400");
    header("Content-Type: application/json");
    
    if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
        http_response_code(200);
        exit;
    }
}

// Send session ID as custom header
function sendSessionHeader() {
    if (session_status() === PHP_SESSION_ACTIVE) {
        header('X-Session-Id: ' . session_id());
    }
}

// Start PHP session
function startSession() {
    if (session_status() === PHP_SESSION_NONE) {
        // Check if session ID is provided in headers (for Flutter Web / cross-origin)
        // Try multiple methods to get the session ID
        $sessionId = null;
        
        // Method 1: Check $_COOKIE (PHP automatically parses Cookie header)
        if (isset($_COOKIE['PHPSESSID'])) {
            $sessionId = $_COOKIE['PHPSESSID'];
        }
        
        // Method 2: Try to get from custom header (if getallheaders is available)
        if (!$sessionId && function_exists('getallheaders')) {
            $headers = getallheaders();
            $sessionId = $headers['X-Session-Id'] ?? null;
        }
        
        // Method 3: Try to get from $_SERVER['HTTP_X_SESSION_ID']
        if (!$sessionId && isset($_SERVER['HTTP_X_SESSION_ID'])) {
            $sessionId = $_SERVER['HTTP_X_SESSION_ID'];
        }
        
        // Method 4: Try to parse from Cookie header manually
        if (!$sessionId && isset($_SERVER['HTTP_COOKIE'])) {
            $cookies = explode(';', $_SERVER['HTTP_COOKIE']);
            foreach ($cookies as $cookie) {
                $parts = explode('=', trim($cookie));
                if (count($parts) == 2 && $parts[0] == 'PHPSESSID') {
                    $sessionId = $parts[1];
                    break;
                }
            }
        }
        
        // Debug: Log what we received
        error_log("startSession: Received session ID: " . ($sessionId ?? 'null'));
        error_log("startSession: Cookies: " . json_encode($_COOKIE));
        error_log("startSession: HTTP_COOKIE: " . ($_SERVER['HTTP_COOKIE'] ?? 'not set'));
        
        // Set session cookie parameters for cross-origin
        session_set_cookie_params([
            'lifetime' => 0,
            'path' => '/',
            'domain' => '',
            'secure' => false, // Set to true in production with HTTPS
            'httponly' => true,
            'samesite' => 'None' // Changed from 'Lax' to 'None' for cross-origin
        ]);
        
        // If session ID provided, use it
        if ($sessionId) {
            session_id($sessionId);
        }
        
        session_start();
        
        error_log("startSession: Session started, user_id: " . ($_SESSION['user_id'] ?? 'not set'));
    }
}

// Initialize session for API (call after CORS headers are set)
startSession();

// Send JSON response
function jsonResponse($data, $statusCode = 200) {
    http_response_code($statusCode);
    echo json_encode($data);
    exit;
}

// Success response
function successResponse($data, $message = 'Success') {
    jsonResponse([
        'success' => true,
        'message' => $message,
        'data' => $data
    ]);
}

// Error response
function errorResponse($message, $statusCode = 400) {
    jsonResponse([
        'success' => false,
        'message' => $message
    ], $statusCode);
}

// Validate required fields
function validateRequired($data, $fields) {
    $missing = [];
    foreach ($fields as $field) {
        if (!isset($data[$field]) || empty(trim($data[$field]))) {
            $missing[] = $field;
        }
    }
    
    if (!empty($missing)) {
        errorResponse("Missing required fields: " . implode(', ', $missing));
    }
}

// Generate unique ID
function generateUniqueId($prefix = '') {
    return $prefix . '_' . time() . '_' . bin2hex(random_bytes(4));
}

// Hash password
function hashPassword($password) {
    return password_hash($password, PASSWORD_BCRYPT);
}

// Verify password
function verifyPassword($password, $hash) {
    return password_verify($password, $hash);
}

// Get JSON input
function getJsonInput() {
    $input = file_get_contents('php://input');
    $data = json_decode($input, true);
    
    if (json_last_error() !== JSON_ERROR_NONE) {
        errorResponse('Invalid JSON input');
    }
    
    return $data;
}

// Sanitize input
function sanitize($data) {
    if (is_array($data)) {
        foreach ($data as $key => $value) {
            $data[$key] = sanitize($value);
        }
        return $data;
    }
    return htmlspecialchars(strip_tags(trim($data)), ENT_QUOTES, 'UTF-8');
}

// Format currency for display
function formatCurrency($amount) {
    return 'KSh ' . number_format($amount, 0, '.', ',');
}

// Convert array to JSON string for storage
function arrayToJson($array) {
    return json_encode($array);
}

// Convert JSON string from storage to array
function jsonToArray($json) {
    if (empty($json)) {
        return [];
    }
    $decoded = json_decode($json, true);
    return is_array($decoded) ? $decoded : [];
}

// Get user role from database
function getUserRole($userId) {
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $result = $stmt->fetch();
    
    return $result['role'] ?? null;
}

// ==================== SESSION-BASED AUTH ====================

/**
 * Login user and set session
 */
function loginUser($user) {
    // Regenerate session ID for security
    session_regenerate_id(true);
    
    // Store user data in session (exclude sensitive data)
    $_SESSION['user_id'] = $user['id'];
    $_SESSION['user_email'] = $user['email'];
    $_SESSION['user_name'] = $user['name'];
    $_SESSION['user_role'] = $user['role'];
    $_SESSION['logged_in'] = true;
    $_SESSION['login_time'] = time();
    
    return true;
}

/**
 * Logout user and destroy session
 */
function logoutUser() {
    // Clear session data
    $_SESSION = [];
    
    // Destroy session
    if (ini_get('session.use_cookies')) {
        $params = session_get_cookie_params();
        setcookie(session_name(), '', time() - 42000,
            $params['path'], $params['domain'],
            $params['secure'], $params['httponly']
        );
    }
    
    session_destroy();
    return true;
}

/**
 * Check if user is logged in
 */
function isLoggedIn() {
    return isset($_SESSION['logged_in']) && $_SESSION['logged_in'] === true;
}

/**
 * Get current logged in user
 */
function getCurrentUser() {
    if (!isLoggedIn()) {
        return null;
    }
    
    return [
        'id' => $_SESSION['user_id'] ?? null,
        'email' => $_SESSION['user_email'] ?? null,
        'name' => $_SESSION['user_name'] ?? null,
        'role' => $_SESSION['user_role'] ?? null
    ];
}

/**
 * Require user to be logged in
 */
function requireLogin() {
    if (!isLoggedIn()) {
        errorResponse('Authentication required. Please login.', 401);
    }
}

/**
 * Get session ID (for debugging)
 */
function getSessionId() {
    return session_id();
}
