<?php
/**
 * Forgot Password API Endpoint
 * POST /api/auth/forgot_password.php
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';
require_once dirname(__DIR__, 2) . '/config/email.php';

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
    validateRequired($data, ['email']);
    
    $email = strtolower(sanitize($data['email']));
    
    // Validate email format
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        errorResponse('Invalid email format');
    }
    
    $db = getDB();
    
    // Find user by email
    $stmt = $db->prepare("SELECT id, name, email FROM users WHERE email = ?");
    $stmt->execute([$email]);
    $user = $stmt->fetch();
    
    if (!$user) {
        // Don't reveal if email exists or not
        successResponse(null, 'If the email exists, a reset link will be sent');
        return;
    }
    
    // Generate reset token
    $token = bin2hex(random_bytes(32));
    $expiresAt = date('Y-m-d H:i:s', time() + 3600); // 1 hour expiry
    
    // Delete any existing tokens for this user
    $stmt = $db->prepare("DELETE FROM password_reset_tokens WHERE user_id = ?");
    $stmt->execute([$user['id']]);
    
    // Insert new token
    $stmt = $db->prepare("INSERT INTO password_reset_tokens (user_id, token, expires_at) VALUES (?, ?, ?)");
    $stmt->execute([$user['id'], $token, $expiresAt]);
    
    // Send reset email
    $emailService = getEmailService();
    $userData = [
        'name' => $user['name'],
        'email' => $user['email']
    ];
    
    $emailService->sendPasswordResetEmail($userData, $token);
    
    // Return success (don't reveal if email was sent or not)
    successResponse(null, 'If the email exists, a reset link will be sent');
    
} catch (PDOException $e) {
    errorResponse('Failed to process request: ' . $e->getMessage(), 500);
}
