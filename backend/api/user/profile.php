<?php
/**
 * User Profile API Endpoint
 * Handles getting and updating user profile
 * Supports multipart form data for image upload
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS and send session header
enableCORS();
sendSessionHeader();

// Handle preflight requests
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

// Get request method
$method = $_SERVER['REQUEST_METHOD'];

if ($method === 'GET') {
    // Get current user profile
    if (!isLoggedIn()) {
        echo json_encode([
            'success' => false,
            'message' => 'Authentication required'
        ]);
        exit;
    }
    
    try {
        $db = getDB();
        $user = getCurrentUser();
        
        $stmt = $db->prepare("SELECT * FROM users WHERE id = ?");
        $stmt->execute([$user['id']]);
        $userData = $stmt->fetch();
        
        if (!$userData) {
            echo json_encode([
                'success' => false,
                'message' => 'User not found'
            ]);
            exit;
        }
        
        echo json_encode([
            'success' => true,
            'message' => 'Profile retrieved successfully',
            'data' => [
                'user' => [
                    'id' => $userData['id'],
                    'name' => $userData['name'],
                    'email' => $userData['email'],
                    'phone' => $userData['phone'],
                    'location' => $userData['location'],
                    'role' => $userData['role'],
                    'profile_image' => $userData['profile_image'],
                    'created_at' => $userData['created_at'],
                    'is_verified' => (bool)$userData['is_verified']
                ]
            ]
        ]);
        
    } catch (PDOException $e) {
        echo json_encode([
            'success' => false,
            'message' => 'Database error: ' . $e->getMessage()
        ]);
    }
    
} elseif ($method === 'POST') {
    // Get input for detection
    $input = json_decode(file_get_contents('php://input'), true);
    
    // Check if this is a multipart form upload (for profile image)
    $isMultipart = !empty($_FILES) && isset($_FILES['profile_image']);
    
    // Check if this is a web request with profile_image_url
    $hasProfileImageUrl = false;
    if ($input && isset($input['profile_image_url'])) {
        $hasProfileImageUrl = true;
    } elseif (isset($_POST['profile_image_url']) && !empty($_POST['profile_image_url'])) {
        $hasProfileImageUrl = true;
    }
    
    if ($isMultipart) {
        // Handle profile image upload
        handleProfileImageUpload();
    } elseif ($hasProfileImageUrl) {
        // Handle web profile image URL update
        handleWebProfileImageUpdate();
    } else {
        // Handle regular JSON profile update
        handleJsonProfileUpdate();
    }
    
} else {
    echo json_encode([
        'success' => false,
        'message' => 'Invalid request method'
    ]);
}

/**
 * Handle profile image upload
 */
function handleProfileImageUpload() {
    if (!isLoggedIn()) {
        echo json_encode([
            'success' => false,
            'message' => 'Authentication required'
        ]);
        exit;
    }
    
    $user = getCurrentUser();
    $userId = $user['id'];
    
    // Check if file was uploaded
    if (!isset($_FILES['profile_image']) || $_FILES['profile_image']['error'] !== UPLOAD_ERR_OK) {
        echo json_encode([
            'success' => false,
            'message' => 'Failed to upload image'
        ]);
        exit;
    }
    
    $file = $_FILES['profile_image'];
    $allowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
    
    // Validate file type
    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mimeType = finfo_file($finfo, $file['tmp_name']);
    finfo_close($finfo);
    
    if (!in_array($mimeType, $allowedTypes)) {
        echo json_encode([
            'success' => false,
            'message' => 'Invalid file type. Only JPG, PNG, GIF and WebP are allowed'
        ]);
        exit;
    }
    
    // Validate file size (max 2MB)
    if ($file['size'] > 2 * 1024 * 1024) {
        echo json_encode([
            'success' => false,
            'message' => 'File too large. Maximum size is 2MB'
        ]);
        exit;
    }
    
    try {
        $db = getDB();
        
        // Get current profile image to delete later
        $stmt = $db->prepare("SELECT profile_image FROM users WHERE id = ?");
        $stmt->execute([$userId]);
        $currentUser = $stmt->fetch();
        $oldImage = $currentUser['profile_image'];
        
        // Create upload directory if it doesn't exist
        // Go up 3 levels from api/user/ to get to project root (fundi/)
        $uploadDir = dirname(__DIR__, 3) . '/uploads/profile/';
        if (!is_dir($uploadDir)) {
            mkdir($uploadDir, 0755, true);
        }
        
        // Generate unique filename
        $extension = pathinfo($file['name'], PATHINFO_EXTENSION);
        $newFilename = 'profile_' . $userId . '_' . time() . '.' . $extension;
        $uploadPath = $uploadDir . $newFilename;
        
        // Move uploaded file
        if (!move_uploaded_file($file['tmp_name'], $uploadPath)) {
            echo json_encode([
                'success' => false,
                'message' => 'Failed to save image'
            ]);
            exit;
        }
        
        // Update database with new image path
        $imageUrl = '/uploads/profile/' . $newFilename;
        $stmt = $db->prepare("UPDATE users SET profile_image = ? WHERE id = ?");
        $stmt->execute([$imageUrl, $userId]);
        
        // Delete old image if it was uploaded locally
        if ($oldImage && strpos($oldImage, '/uploads/') !== false) {
            $oldPath = dirname(__DIR__, 3) . $oldImage;
            if (file_exists($oldPath)) {
                unlink($oldPath);
            }
        }
        
        echo json_encode([
            'success' => true,
            'message' => 'Profile picture updated successfully',
            'data' => [
                'profile_image' => $imageUrl
            ]
        ]);
        
    } catch (PDOException $e) {
        echo json_encode([
            'success' => false,
            'message' => 'Database error: ' . $e->getMessage()
        ]);
    }
}

/**
 * Handle web profile image URL update (for Flutter Web)
 * Supports both URL and base64 encoded images
 */
function handleWebProfileImageUpdate() {
    // Get input (can be JSON or form data)
    $input = json_decode(file_get_contents('php://input'), true);
    $imageUrl = '';
    $imageBase64 = '';
    
    // Check for base64 image data (for Flutter Web)
    if ($input && isset($input['profile_image_base64'])) {
        $imageBase64 = $input['profile_image_base64'];
    } elseif (isset($_POST['profile_image_base64'])) {
        $imageBase64 = $_POST['profile_image_base64'];
    }
    
    // Check for image URL
    if ($input && isset($input['profile_image_url'])) {
        $imageUrl = sanitize($input['profile_image_url']);
    } elseif (isset($_POST['profile_image_url'])) {
        $imageUrl = sanitize($_POST['profile_image_url']);
    }
    
    // Use session-based authentication
    if (!isLoggedIn()) {
        echo json_encode([
            'success' => false,
            'message' => 'Authentication required'
        ]);
        exit;
    }
    
    $user = getCurrentUser();
    $userId = $user['id'];
    
    try {
        $db = getDB();
        
        // If base64 image provided, save it to file
        if (!empty($imageBase64)) {
            // Get current profile image to delete later
            $stmt = $db->prepare("SELECT profile_image FROM users WHERE id = ?");
            $stmt->execute([$userId]);
            $currentUser = $stmt->fetch();
            $oldImage = $currentUser['profile_image'];
            
            // Decode base64 image
            $imageData = base64_decode($imageBase64);
            if ($imageData === false) {
                echo json_encode([
                    'success' => false,
                    'message' => 'Invalid base64 image data'
                ]);
                exit;
            }
            
            // Determine file type from base64 data
            $finfo = new finfo(FILEINFO_MIME_TYPE);
            $mimeType = $finfo->buffer($imageData);
            
            $allowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
            if (!in_array($mimeType, $allowedTypes)) {
                echo json_encode([
                    'success' => false,
                    'message' => 'Invalid image type. Only JPG, PNG, GIF and WebP are allowed'
                ]);
                exit;
            }
            
            // Set appropriate extension
            $extension = 'jpg';
            if ($mimeType === 'image/png') $extension = 'png';
            elseif ($mimeType === 'image/gif') $extension = 'gif';
            elseif ($mimeType === 'image/webp') $extension = 'webp';
            
            // Create upload directory if it doesn't exist
            $uploadDir = dirname(__DIR__, 3) . '/uploads/profile/';
            if (!is_dir($uploadDir)) {
                mkdir($uploadDir, 0755, true);
            }
            
            // Generate unique filename
            $newFilename = 'profile_' . $userId . '_' . time() . '.' . $extension;
            $uploadPath = $uploadDir . $newFilename;
            
            // Save the image file
            if (file_put_contents($uploadPath, $imageData) === false) {
                echo json_encode([
                    'success' => false,
                    'message' => 'Failed to save image'
                ]);
                exit;
            }
            
            $imageUrl = '/uploads/profile/' . $newFilename;
            
            // Delete old image if it was uploaded locally
            if ($oldImage && strpos($oldImage, '/uploads/') !== false) {
                $oldPath = dirname(__DIR__, 3) . $oldImage;
                if (file_exists($oldPath)) {
                    unlink($oldPath);
                }
            }
        }
        
        // If no image URL or base64, return error
        if (empty($imageUrl)) {
            echo json_encode([
                'success' => false,
                'message' => 'Image is required'
            ]);
            exit;
        }
        
        // Update with the image URL
        $stmt = $db->prepare("UPDATE users SET profile_image = ? WHERE id = ?");
        $stmt->execute([$imageUrl, $userId]);
        
        echo json_encode([
            'success' => true,
            'message' => 'Profile picture updated successfully',
            'data' => [
                'profile_image' => $imageUrl
            ]
        ]);
        
    } catch (PDOException $e) {
        echo json_encode([
            'success' => false,
            'message' => 'Database error: ' . $e->getMessage()
        ]);
    }
}

/**
 * Handle JSON profile update
 */
function handleJsonProfileUpdate() {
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
}
