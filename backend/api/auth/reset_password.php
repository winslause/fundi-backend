<?php
/**
 * Reset Password API Endpoint
 * POST /api/auth/reset_password.php
 */

// Clean any output buffers at the start
if (ob_get_level()) {
    ob_end_clean();
}

error_reporting(0);
ini_set('display_errors', 0);

// Include database config first (no session needed)
require_once dirname(__DIR__, 2) . '/config/database.php';

// Enable CORS
$origin = $_SERVER['HTTP_ORIGIN'] ?? '*';
header("Access-Control-Allow-Origin: $origin");
header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With, X-Session-Id");
header("Access-Control-Allow-Credentials: true");
header("Content-Type: application/json");

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

// Only allow POST requests
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(['success' => false, 'message' => 'Method not allowed']);
    exit;
}

try {
    // Get input data
    $input = file_get_contents('php://input');
    $data = json_decode($input, true);
    
    if (json_last_error() !== JSON_ERROR_NONE) {
        echo json_encode(['success' => false, 'message' => 'Invalid JSON input']);
        exit;
    }
    
    // Validate required fields
    if (!isset($data['token']) || empty(trim($data['token']))) {
        echo json_encode(['success' => false, 'message' => 'Missing token']);
        exit;
    }
    
    if (!isset($data['password']) || empty($data['password'])) {
        echo json_encode(['success' => false, 'message' => 'Missing password']);
        exit;
    }
    
    $token = htmlspecialchars(strip_tags(trim($data['token'])));
    $password = $data['password'];
    
    // Validate password length
    if (strlen($password) < 6) {
        echo json_encode(['success' => false, 'message' => 'Password must be at least 6 characters']);
        exit;
    }
    
    $db = getDB();
    
    // Find valid token
    $stmt = $db->prepare("
        SELECT prt.user_id, u.name, u.email 
        FROM password_reset_tokens prt
        JOIN users u ON prt.user_id = u.id
        WHERE prt.token = ? AND prt.used_at IS NULL AND prt.expires_at > NOW()
    ");
    $stmt->execute([$token]);
    $resetRequest = $stmt->fetch();
    
    if (!$resetRequest) {
        echo json_encode(['success' => false, 'message' => 'Invalid or expired reset token']);
        return;
    }
    
    // Hash new password
    $hashedPassword = password_hash($password, PASSWORD_BCRYPT);
    
    // Update user password
    $db->beginTransaction();
    
    $stmt = $db->prepare("UPDATE users SET password = ? WHERE id = ?");
    $stmt->execute([$hashedPassword, $resetRequest['user_id']]);
    
    // Mark token as used
    $stmt = $db->prepare("UPDATE password_reset_tokens SET used_at = NOW() WHERE token = ?");
    $stmt->execute([$token]);
    
    // Invalidate all other tokens for this user
    $stmt = $db->prepare("DELETE FROM password_reset_tokens WHERE user_id = ? AND used_at IS NULL");
    $stmt->execute([$resetRequest['user_id']]);
    
    $db->commit();
    
    echo json_encode([
        'success' => true, 
        'message' => 'Password reset successful. You can now login with your new password'
    ]);
    
} catch (PDOException $e) {
    if (isset($db)) {
        $db->rollBack();
    }
    error_log("PDO Exception: " . $e->getMessage());
    http_response_code(500);
    echo json_encode(['success' => false, 'message' => 'Failed to reset password']);
} catch (Exception $e) {
    error_log("General Exception: " . $e->getMessage());
    http_response_code(500);
    echo json_encode(['success' => false, 'message' => 'An error occurred']);
}
