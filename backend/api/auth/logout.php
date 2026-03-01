<?php
/**
 * Logout API Endpoint
 * POST /api/auth/logout.php
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Only allow POST requests
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    errorResponse('Method not allowed', 405);
}

// Logout user
logoutUser();

successResponse(null, 'Logout successful');
