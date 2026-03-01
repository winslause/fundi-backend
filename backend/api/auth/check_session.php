<?php
/**
 * Check Session API Endpoint
 * GET /api/auth/check_session.php
 * Returns the current logged in user info if session is active
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Send session ID as custom header
sendSessionHeader();

// Only allow GET requests
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    errorResponse('Method not allowed', 405);
}

// Check if user is logged in via session
if (isLoggedIn()) {
    $user = getCurrentUser();
    
    // Get full user data from database
    $db = getDB();
    $stmt = $db->prepare("
        SELECT id, unique_id, name, email, phone, role, 
               profile_image, location, bio, title, hourly_rate,
               is_available, is_verified, is_featured, rating, 
               review_count, jobs_completed, earnings
        FROM users WHERE id = ?
    ");
    $stmt->execute([$user['id']]);
    $userData = $stmt->fetch();
    
    if ($userData) {
        // Get session ID for client
        $sessionId = session_id();
        
        successResponse([
            'logged_in' => true,
            'session_id' => $sessionId,
            'user' => [
                'id' => $userData['id'],
                'unique_id' => $userData['unique_id'],
                'name' => $userData['name'],
                'email' => $userData['email'],
                'phone' => $userData['phone'],
                'role' => $userData['role'],
                'profile_image' => $userData['profile_image'],
                'location' => $userData['location'],
                'bio' => $userData['bio'],
                'title' => $userData['title'],
                'hourly_rate' => (float)$userData['hourly_rate'],
                'is_available' => (bool)$userData['is_available'],
                'is_verified' => (bool)$userData['is_verified'],
                'is_featured' => (bool)$userData['is_featured'],
                'rating' => (float)$userData['rating'],
                'review_count' => (int)$userData['review_count'],
                'jobs_completed' => (int)$userData['jobs_completed'],
                'earnings' => (float)$userData['earnings'],
                'created_at' => $userData['created_at']
            ]
        ], 'User is logged in');
    } else {
        // User no longer exists in database
        logoutUser();
        successResponse(['logged_in' => false], 'User not found');
    }
} else {
    successResponse(['logged_in' => false], 'User is not logged in');
}
