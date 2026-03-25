<?php
/**
 * Simple CORS Preflight Handler
 * Place this in the api/jobs folder to handle OPTIONS requests
 */

// Only handle preflight
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    header("Access-Control-Allow-Origin: *");
    header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS, PATCH");
    header("Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With, X-Session-Id, Accept, Origin, Cache-Control, X-Token");
    header("Access-Control-Allow-Credentials: true");
    header("Access-Control-Max-Age: 86400");
    header("Content-Type: text/plain");
    http_response_code(200);
    exit;
}

// If not OPTIONS, redirect to the main jobs endpoint
header("Location: ../index.php/jobs/all");
exit;