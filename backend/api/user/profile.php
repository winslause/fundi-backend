<?php
// Enable error logging for debugging
ini_set('display_errors', 1);
ini_set('display_startup_errors', 1);
error_log('Profile update request received');

header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Cookie, X-Requested-With');

// Handle preflight requests
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Get request method
$method = $_SERVER['REQUEST_METHOD'];

if ($method === 'POST') {
    // Get JSON input
    $input = json_decode(file_get_contents('php://input'), true);
    
    if (!$input) {
        echo json_encode([
            'success' => false,
            'message' => 'Invalid input'
        ]);
        exit;
    }
    
    // Email is required for authentication (simple email-based session)
    $email = sanitize($input['email'] ?? '');
    $name = sanitize($input['name'] ?? '');
    $phone = sanitize($input['phone'] ?? '');
    $location = sanitize($input['location'] ?? null);
    
    // Validate email is provided
    if (empty($email)) {
        echo json_encode([
            'success' => false,
            'message' => 'Email is required for authentication'
        ]);
        exit;
    }
    
    // Validate email format
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        echo json_encode([
            'success' => false,
            'message' => 'Invalid email format'
        ]);
        exit;
    }
    
    try {
        $db = getDB();
        
        // Find user by email
        $stmt = $db->prepare("SELECT * FROM users WHERE email = ?");
        $stmt->execute([$email]);
        $user = $stmt->fetch();
        
        if (!$user) {
            echo json_encode([
                'success' => false,
                'message' => 'User not found'
            ]);
            exit;
        }
        
        $user_id = $user['id'];
        
        // Validate required fields for update
        if (empty($name) || empty($phone)) {
            echo json_encode([
                'success' => false,
                'message' => 'Name and phone are required'
            ]);
            exit;
        }
        
        // Check if new email is already taken by another user
        if ($email !== $user['email']) {
            $check_stmt = $db->prepare("SELECT id FROM users WHERE email = ? AND id != ?");
            $check_stmt->execute([$email, $user_id]);
            $check_result = $check_stmt->fetch();
            
            if ($check_result) {
                echo json_encode([
                    'success' => false,
                    'message' => 'Email already in use by another account'
                ]);
                exit;
            }
        }
        
        // Update user profile
        $update_stmt = $db->prepare("UPDATE users SET name = ?, email = ?, phone = ?, location = ? WHERE id = ?");
        $update_stmt->execute([$name, $email, $phone, $location, $user_id]);
        
        // Get updated user data
        $updated_stmt = $db->prepare("SELECT * FROM users WHERE id = ?");
        $updated_stmt->execute([$user_id]);
        $updated_user = $updated_stmt->fetch();
        
        echo json_encode([
            'success' => true,
            'message' => 'Profile updated successfully',
            'data' => [
                'user' => [
                    'id' => $updated_user['id'],
                    'name' => $updated_user['name'],
                    'email' => $updated_user['email'],
                    'phone' => $updated_user['phone'],
                    'location' => $updated_user['location'],
                    'role' => $updated_user['role'],
                    'profile_image' => $updated_user['profile_image'],
                    'created_at' => $updated_user['created_at'],
                    'is_verified' => (bool)$updated_user['is_verified']
                ]
            ]
        ]);
        
    } catch (PDOException $e) {
        echo json_encode([
            'success' => false,
            'message' => 'Database error: ' . $e->getMessage()
        ]);
    }
    
} else {
    echo json_encode([
        'success' => false,
        'message' => 'Invalid request method'
    ]);
}
