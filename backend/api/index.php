<?php
/**
 * API Index File
 * Handles routing for all API endpoints
 * Returns JSON responses only
 */

// Set JSON content type
header('Content-Type: application/json');

// Disable HTML error display and enable JSON error logging
ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);
error_reporting(E_ALL);

// Custom error handler to return JSON errors
set_error_handler(function($severity, $message, $file, $line) {
    // Log error but don't output anything in production
    error_log("PHP Error: $message in $file on line $line");
    return true;
});

// Custom exception handler
set_exception_handler(function($exception) {
    http_response_code(500);
    echo json_encode([
        'success' => false,
        'message' => 'Internal server error'
    ]);
    exit;
});

// Get the request path
$requestUri = $_SERVER['REQUEST_URI'];
$scriptName = dirname($_SERVER['SCRIPT_NAME']);

// Remove the script name from the request URI to get the path
$path = str_replace($scriptName, '', $requestUri);
$path = str_replace('/api', '', $path);
$path = trim($path, '/');

// Parse query string
parse_str($_SERVER['QUERY_STRING'] ?? '', $queryParams);

// Get request method
$method = $_SERVER['REQUEST_METHOD'];

// Simple router
$routes = [
    // Auth routes
    'auth/login' => ['file' => 'auth/login.php', 'method' => 'POST'],
    'auth/logout' => ['file' => 'auth/logout.php', 'method' => 'POST'],
    'auth/check_session' => ['file' => 'auth/check_session.php', 'method' => 'GET'],
    'auth/signup' => ['file' => 'auth/signup.php', 'method' => 'POST'],
    'auth/forgot_password' => ['file' => 'auth/forgot_password.php', 'method' => 'POST'],
    'auth/reset_password' => ['file' => 'auth/reset_password.php', 'method' => 'POST'],
    
    // Fundi routes
    'fundi/list' => ['file' => 'fundi/list.php', 'method' => 'GET'],
    'fundi/dashboard' => ['file' => 'fundi/dashboard.php', 'method' => 'GET'],
    
    // Client routes
    'client/dashboard' => ['file' => 'client/dashboard.php', 'method' => 'GET'],
    
    // Messages routes
    'messages/send' => ['file' => 'messages/send.php', 'method' => 'POST'],
    'messages/conversations' => ['file' => 'messages/conversations.php', 'method' => 'GET'],
    'messages/get' => ['file' => 'messages/get.php', 'method' => 'GET'],
    
    // User routes
    'user/status' => ['file' => 'user/status.php', 'method' => 'POST'],
    
    // Homepage route
    'homepage/data' => ['file' => 'homepage/data.php', 'method' => 'GET'],
    
    // Contact route
    'contact/submit' => ['file' => 'contact/submit.php', 'method' => 'POST'],
    
    // Admin routes
    'admin/dashboard' => ['file' => 'admin/dashboard.php', 'method' => 'GET'],
    'admin/users' => ['file' => 'admin/users.php', 'method' => 'GET'],
    'admin/jobs' => ['file' => 'admin/jobs.php', 'method' => 'GET'],
    'admin/categories' => ['file' => 'admin/categories.php', 'method' => 'GET'],
];

// Check if route exists
if (isset($routes[$path])) {
    $route = $routes[$path];
    
    // Check method
    if ($route['method'] !== $method) {
        http_response_code(405);
        echo json_encode([
            'success' => false,
            'message' => 'Method not allowed'
        ]);
        exit;
    }
    
    // Include the route file
    $filePath = __DIR__ . '/api/' . $route['file'];
    
    if (file_exists($filePath)) {
        require_once $filePath;
    } else {
        http_response_code(404);
        echo json_encode([
            'success' => false,
            'message' => 'Endpoint not found'
        ]);
    }
} else {
    // Root endpoint - return API info
    http_response_code(200);
    echo json_encode([
        'success' => true,
        'message' => 'Fundi Marketplace API',
        'version' => '1.0.0',
        'endpoints' => array_keys($routes)
    ]);
}
