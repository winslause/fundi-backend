<?php
/**
 * CORS Preflight Handler
 * This file handles all OPTIONS preflight requests
 * It should be included at the very top of every API file
 */

// Set CORS headers
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS, PATCH");
header("Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With, X-Session-Id, Accept, Origin, Cache-Control, X-Token");
header("Access-Control-Allow-Credentials: true");
header("Access-Control-Max-Age: 86400");
header("Content-Type: application/json");
header("X-Content-Type-Options: nosniff");

// Return 200 for preflight
http_response_code(200);
exit;