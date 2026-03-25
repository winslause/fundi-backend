<?php
/**
 * API Index File
 * Handles routing for all API endpoints
 * Returns JSON responses only
 */

// Handle preflight requests early - use the universal cors handler
require_once __DIR__ . '/cors_handler.php';
require_once __DIR__ . '/config/helpers.php';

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

// Simple router - use array of arrays to allow multiple methods per route
$routes = [
    // Auth routes
    'auth/login' => ['file' => 'auth/login.php', 'methods' => ['POST']],
    'auth/logout' => ['file' => 'auth/logout.php', 'methods' => ['POST']],
    'auth/check_session' => ['file' => 'auth/check_session.php', 'methods' => ['GET']],
    'auth/signup' => ['file' => 'auth/signup.php', 'methods' => ['POST']],
    'auth/forgot_password' => ['file' => 'auth/forgot_password.php', 'methods' => ['POST']],
    'auth/reset_password' => ['file' => 'auth/reset_password.php', 'methods' => ['POST']],
    
    // Fundi routes
    'fundi/list' => ['file' => 'fundi/list.php', 'methods' => ['GET']],
    'fundi/dashboard' => ['file' => 'fundi/dashboard.php', 'methods' => ['GET']],
    'fundi/jobs' => ['file' => 'fundi/jobs.php', 'methods' => ['POST']],
    'fundi/apply' => ['file' => 'fundi/apply.php', 'methods' => ['POST']],
    'fundi/skills' => ['file' => 'fundi/skills.php', 'methods' => ['GET', 'PUT']],
    
    // Jobs routes (public)
    'jobs/all' => ['file' => 'jobs/all.php', 'methods' => ['GET']],
    
    // Client routes
    'client/dashboard' => ['file' => 'client/dashboard.php', 'methods' => ['GET']],
    'client/jobs' => ['file' => 'client/jobs.php', 'methods' => ['GET', 'POST']],
    'client/applications' => ['file' => 'client/applications.php', 'methods' => ['POST', 'GET']],
    
    // Messages routes
    'messages/send' => ['file' => 'messages/send.php', 'methods' => ['POST']],
    'messages/conversations' => ['file' => 'messages/conversations.php', 'methods' => ['GET']],
    'messages/get' => ['file' => 'messages/get.php', 'methods' => ['GET']],
    'messages/quotations' => ['file' => 'messages/quotations.php', 'methods' => ['GET', 'POST', 'PUT']],
    
    // User routes
    'user/status' => ['file' => 'user/status.php', 'methods' => ['POST', 'GET']],
    'user/profile' => ['file' => 'user/profile.php', 'methods' => ['POST', 'PUT']],
    'user/location' => ['file' => 'user/location.php', 'methods' => ['GET', 'POST']],
    'user/review' => ['file' => 'user/review.php', 'methods' => ['GET', 'POST']],
    
    // Homepage route
    'homepage/data' => ['file' => 'homepage/data.php', 'methods' => ['GET']],
    
    // Contact route
    'contact/submit' => ['file' => 'contact/submit.php', 'methods' => ['POST']],
    
    // Categories and skills (public)
    'categories' => ['file' => 'categories.php', 'methods' => ['GET']],
    'skills' => ['file' => 'skills.php', 'methods' => ['GET', 'POST']],
    
    // Admin routes
    'admin/dashboard' => ['file' => 'admin/dashboard.php', 'methods' => ['GET']],
    'admin/users' => ['file' => 'admin/users.php', 'methods' => ['GET', 'POST', 'PUT', 'DELETE']],
    'admin/jobs' => ['file' => 'admin/jobs.php', 'methods' => ['GET', 'POST', 'PUT', 'DELETE']],
    'admin/categories' => ['file' => 'admin/categories.php', 'methods' => ['GET', 'POST', 'PUT', 'DELETE']],
];

// Check if route exists
if (isset($routes[$path])) {
    $route = $routes[$path];
    
    // Check if method is allowed
    if (!in_array($method, $route['methods'])) {
        http_response_code(405);
        echo json_encode([
            'success' => false,
            'message' => 'Method not allowed. Allowed methods: ' . implode(', ', $route['methods'])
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
