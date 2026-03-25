<?php
/**
 * Forgot Password API Endpoint
 */

// Clean all output buffers
while (ob_get_level()) {
    ob_end_clean();
}

error_reporting(0);
ini_set('display_errors', 0);

header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    echo json_encode(['success' => false, 'error' => 'Method not allowed']);
    exit;
}

require_once dirname(__DIR__, 2) . '/db.php';
require_once dirname(__DIR__, 2) . '/mailer.php';

try {
    $data = json_decode(file_get_contents('php://input'), true);

    if (!$data || !isset($data['email'])) {
        throw new Exception('Email is required');
    }

    $stmt = $pdo->prepare("SELECT id, name FROM users WHERE email = ?");
    $stmt->execute([$data['email']]);
    $user = $stmt->fetch();

    if (!$user) {
        echo json_encode([
            'success' => true,
            'message' => 'If an account with that email exists, we have sent a password reset link.'
        ]);
        exit;
    }

    $resetToken = bin2hex(random_bytes(32));
    $resetExpires = gmdate('Y-m-d H:i:s', strtotime('+1 hour'));

    $stmt = $pdo->prepare("DELETE FROM password_reset_tokens WHERE user_id = ?");
    $stmt->execute([$user['id']]);

    $stmt = $pdo->prepare("INSERT INTO password_reset_tokens (user_id, token, expires_at) VALUES (?, ?, ?)");
    $stmt->execute([$user['id'], $resetToken, $resetExpires]);

    // Send styled reset email
    sendPasswordResetEmail($data['email'], $resetToken, $user['name']);

    echo json_encode([
        'success' => true,
        'message' => 'Password reset link sent to your email.'
    ]);
    exit;

} catch (Exception $e) {
    http_response_code(400);
    echo json_encode([
        'success' => false,
        'error' => $e->getMessage()
    ]);
    exit;
}

function sendPasswordResetEmail($email, $token, $name) {
    $subject = 'Reset Your Fundi Marketplace Password';
    $resetLink = "https://fundi-marketplace.com/reset-password?token=" . $token;
    
    $content = '
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <div style="background: linear-gradient(135deg, #B87333, #CD7F32); padding: 30px; text-align: center;">
            <h1 style="color: white; margin: 0;">Reset Your Password</h1>
        </div>
        <div style="padding: 30px; background: #f9f9f9;">
            <h2 style="color: #333;">Hi ' . $name . ',</h2>
            <p style="color: #666; line-height: 1.6;">We received a request to reset your password. Click the button below to create a new password:</p>
            
            <div style="text-align: center; margin: 30px 0;">
                <a href="' . $resetLink . '" style="display: inline-block; padding: 12px 30px; background: #B87333; color: white; text-decoration: none; border-radius: 5px;">Reset Password</a>
            </div>
            
            <div style="background: #fff3cd; padding: 15px; border-left: 4px solid #ffc107; margin: 20px 0;">
                <strong>Important:</strong>
                <ul style="margin: 10px 0 0 0; padding-left: 20px; color: #666;">
                    <li>This link will expire in 1 hour</li>
                    <li>If you didn\'t request this, please ignore this email</li>
                    <li>Never share this link with anyone</li>
                </ul>
            </div>
            
            <p style="color: #666; font-size: 14px;">If the button doesn\'t work, copy and paste this link into your browser:</p>
            <p style="color: #B87333; font-size: 14px; word-break: break-all;">' . $resetLink . '</p>
        </div>
        <div style="padding: 20px; text-align: center; color: #999; font-size: 12px; background: #f5f5f5;">
            <p>&copy; ' . date('Y') . ' Fundi Marketplace. All rights reserved.</p>
        </div>
    </div>
    ';

    sendSMTPEmail($email, $subject, $content);
}
