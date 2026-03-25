<?php
/**
 * Universal CORS Handler
 * Include this at the VERY TOP of every API file before ANY other code
 * This ensures CORS headers are set before any output
 */

// Get the request method
$requestMethod = $_SERVER['REQUEST_METHOD'];

// Get the origin header
$origin = $_SERVER['HTTP_ORIGIN'] ?? '*';

// For development, allow all origins
// In production, you can restrict this to specific domains
$allowedOrigins = [
    '*',
    'http://localhost',
    'http://localhost:8080',
    'http://localhost:5000',
    'http://localhost:63263',
    'http://127.0.0.1',
    'http://127.0.0.1:8080',
    'http://127.0.0.1:5000',
];

// Allow requests from local network IPs
$host = isset($_SERVER['HTTP_ORIGIN']) ? parse_url($_SERVER['HTTP_ORIGIN'], PHP_URL_HOST) : '';
if (preg_match('/^(192\.168\.|10\.|172\.(1[6-9]|2[0-9]|3[0-1])\.)/', $host)) {
    $allowedOrigins[] = $_SERVER['HTTP_ORIGIN'];
}

// Check if the origin is in the allowed list or allow all
if (in_array($origin, $allowedOrigins) || in_array('*', $allowedOrigins)) {
    header("Access-Control-Allow-Origin: *");
} else {
    header("Access-Control-Allow-Origin: *");
}

header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS, PATCH");
header("Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With, X-Session-Id, Accept, Origin, Cache-Control, X-Token");
header("Access-Control-Allow-Credentials: true");
header("Access-Control-Max-Age: 86400");
header("Content-Type: application/json");
header("X-Content-Type-Options: nosniff");

// Handle preflight request immediately
if ($requestMethod === 'OPTIONS') {
    http_response_code(200);
    // Don't exit immediately - let the script continue but don't process further
    // The calling script should check this and return early if needed
    exit;
}

// Function to check if this is a preflight request
function isPreflightRequest(): bool {
    return $_SERVER['REQUEST_METHOD'] === 'OPTIONS';
}

// Function to send CORS headers only (for use in the middle of scripts if needed)
function sendCorsHeadersOnly(): void {
    header("Access-Control-Allow-Origin: *");
    header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS, PATCH");
    header("Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With, X-Session-Id, Accept, Origin, Cache-Control, X-Token");
    header("Access-Control-Allow-Credentials: true");
    header("Access-Control-Max-Age: 86400");
}