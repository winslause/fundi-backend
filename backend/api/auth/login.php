<?php
/**
 * Login API Endpoint
 * POST /api/auth/login.php
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Send session ID as custom header
sendSessionHeader();

// Only allow POST requests
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    errorResponse('Method not allowed', 405);
}

try {
    // Get input data
    $data = getJsonInput();
    
    // Validate required fields
    validateRequired($data, ['email', 'password']);
    
    $email = strtolower(sanitize($data['email']));
    $password = $data['password'];
    
    $db = getDB();
    
    // Find user by email
    $stmt = $db->prepare("
        SELECT id, unique_id, name, email, phone, password, role, 
               profile_image, location, bio, title, hourly_rate,
               is_available, is_verified, is_featured, rating, 
               review_count, jobs_completed, earnings
        FROM users WHERE email = ?
    ");
    $stmt->execute([$email]);
    $user = $stmt->fetch();
    
    if (!$user) {
        errorResponse('Invalid email or password');
    }
    
    // Verify password
    if (!verifyPassword($password, $user['password'])) {
        errorResponse('Invalid email or password');
    }
    
    // Get fundi-specific data if user is a fundi
    $skills = [];
    $certifications = [];
    $languages = [];
    $portfolio = [];
    
    if ($user['role'] === 'fundi') {
        // Get skills
        $stmt = $db->prepare("SELECT skill FROM fundi_skills WHERE fundi_id = ?");
        $stmt->execute([$user['id']]);
        $skillsResult = $stmt->fetchAll();
        $skills = array_column($skillsResult, 'skill');
        
        // Get certifications
        $stmt = $db->prepare("SELECT certification FROM fundi_certifications WHERE fundi_id = ?");
        $stmt->execute([$user['id']]);
        $certResult = $stmt->fetchAll();
        $certifications = array_column($certResult, 'certification');
        
        // Get languages
        $stmt = $db->prepare("SELECT language FROM fundi_languages WHERE fundi_id = ?");
        $stmt->execute([$user['id']]);
        $langResult = $stmt->fetchAll();
        $languages = array_column($langResult, 'language');
        
        // Get portfolio
        $stmt = $db->prepare("
            SELECT id, title, description, image_url, completed_at 
            FROM portfolio_items WHERE fundi_id = ?
            ORDER BY completed_at DESC
        ");
        $stmt->execute([$user['id']]);
        $portfolio = $stmt->fetchAll();
    }
    
    // Login user using session
    loginUser($user);
    
    // Get session ID for client to store
    $sessionId = session_id();
    
    // Debug: Log session data
    error_log("Login: Session ID: " . $sessionId);
    error_log("Login: User ID: " . $_SESSION['user_id']);
    error_log("Login: User role: " . $_SESSION['user_role']);
    
    // Ensure session is written to disk
    session_write_close();
    
    // Format user data
    $userData = [
        'id' => $user['id'],
        'unique_id' => $user['unique_id'],
        'name' => $user['name'],
        'email' => $user['email'],
        'phone' => $user['phone'],
        'role' => $user['role'],
        'profile_image' => $user['profile_image'],
        'location' => $user['location'],
        'bio' => $user['bio'],
        'title' => $user['title'],
        'hourly_rate' => (float)$user['hourly_rate'],
        'is_available' => (bool)$user['is_available'],
        'is_verified' => (bool)$user['is_verified'],
        'is_featured' => (bool)$user['is_featured'],
        'rating' => (float)$user['rating'],
        'review_count' => (int)$user['review_count'],
        'jobs_completed' => (int)$user['jobs_completed'],
        'earnings' => (float)$user['earnings'],
        'created_at' => $user['created_at']
    ];
    
    // Add fundi-specific data
    if ($user['role'] === 'fundi') {
        $userData['skills'] = $skills;
        $userData['certifications'] = $certifications;
        $userData['languages'] = $languages;
        $userData['portfolio'] = $portfolio;
    }
    
    successResponse([
        'user' => $userData,
        'session_id' => $sessionId
    ], 'Login successful');
    
} catch (PDOException $e) {
    errorResponse('Login failed: ' . $e->getMessage(), 500);
}
