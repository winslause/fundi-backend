<?php
/**
 * Reset Password API Endpoint
 * POST /api/auth/reset_password.php
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Only allow POST requests
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    errorResponse('Method not allowed', 405);
}

try {
    // Get input data
    $data = getJsonInput();
    
    // Validate required fields
    validateRequired($data, ['token', 'password']);
    
    $token = sanitize($data['token']);
    $password = $data['password'];
    
    // Validate password length
    if (strlen($password) < 6) {
        errorResponse('Password must be at least 6 characters');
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
        errorResponse('Invalid or expired reset token');
    }
    
    // Hash new password
    $hashedPassword = hashPassword($password);
    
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
    
    successResponse(null, 'Password reset successful. You can now login with your new password');
    
} catch (PDOException $e) {
    if (isset($db)) {
        $db->rollBack();
    }
    errorResponse('Failed to reset password: ' . $e->getMessage(), 500);
}
