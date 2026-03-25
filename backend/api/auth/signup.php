<?php
/**
 * Signup API Endpoint
 * POST /api/auth/signup.php
 */

// Clean output
while (ob_get_level()) { ob_end_clean(); }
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

    if (!$data || !isset($data['name'], $data['email'], $data['phone'], $data['password'], $data['role'])) {
        throw new Exception('Missing required fields');
    }

    $name = sanitize($data['name']);
    $email = strtolower(sanitize($data['email']));
    $phone = sanitize($data['phone']);
    $password = $data['password'];
    $role = sanitize($data['role']);
    
    if (!in_array($role, ['client', 'fundi'])) {
        throw new Exception('Invalid role');
    }
    
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        throw new Exception('Invalid email format');
    }
    
    if (strlen($password) < 6) {
        throw new Exception('Password must be at least 6 characters');
    }
    
    // Check if email exists
    $stmt = $pdo->prepare("SELECT id FROM users WHERE email = ?");
    $stmt->execute([$email]);
    
    if ($stmt->fetch()) {
        throw new Exception('Email already registered');
    }
    
    // Generate unique ID
    $uniqueId = $role . '_' . time() . '_' . bin2hex(random_bytes(4));
    
    // Hash password
    $hashedPassword = password_hash($password, PASSWORD_BCRYPT);
    
    // Insert user
    $pdo->beginTransaction();
    
    $stmt = $pdo->prepare("INSERT INTO users (unique_id, name, email, phone, password, role, is_verified) VALUES (?, ?, ?, ?, ?, ?, ?)");
    $isVerified = 1;
    $stmt->execute([$uniqueId, $name, $email, $phone, $hashedPassword, $role, $isVerified]);
    
    $userId = $pdo->lastInsertId();
    
    if ($role === 'client') {
        $stmt = $pdo->prepare("INSERT INTO clients (user_id) VALUES (?)");
        $stmt->execute([$userId]);
    }
    
    $pdo->commit();
    
    // Send welcome email
    sendWelcomeEmail($email, $name, $role);
    
    // Return success
    echo json_encode([
        'success' => true,
        'message' => 'Registration successful',
        'data' => [
            'user' => [
                'id' => $userId,
                'unique_id' => $uniqueId,
                'name' => $name,
                'email' => $email,
                'phone' => $phone,
                'role' => $role,
                'is_verified' => (bool)$isVerified
            ]
        ]
    ]);

} catch (Exception $e) {
    if (isset($pdo) && $pdo->inTransaction()) {
        $pdo->rollBack();
    }
    http_response_code(400);
    echo json_encode(['success' => false, 'error' => $e->getMessage()]);
}

function sanitize($data) {
    return htmlspecialchars(strip_tags(trim($data)), ENT_QUOTES, 'UTF-8');
}

function sendWelcomeEmail($email, $name, $role) {
    $subject = 'Welcome to Fundi Marketplace!';
    
    $content = '
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <div style="background: linear-gradient(135deg, #B87333, #CD7F32); padding: 30px; text-align: center;">
            <h1 style="color: white; margin: 0;">Welcome to Fundi Marketplace!</h1>
        </div>
        <div style="padding: 30px; background: #f9f9f9;">
            <h2 style="color: #333;">Hi ' . $name . ',</h2>
            <p style="color: #666; line-height: 1.6;">Thank you for joining Fundi Marketplace! We\'re excited to have you as a <strong>' . ucfirst($role) . '</strong>.</p>
            <p style="color: #666; line-height: 1.6;">With your account, you can:</p>
            <ul style="color: #666; line-height: 1.8;">
                <li>Find skilled fundis for your projects</li>
                <li>Post jobs and receive applications</li>
                <li>Track your projects in one place</li>
                <li>Connect with professionals</li>
            </ul>
            <div style="text-align: center; margin: 30px 0;">
                <a href="https://fundi-marketplace.com" style="display: inline-block; padding: 12px 30px; background: #B87333; color: white; text-decoration: none; border-radius: 5px;">Get Started</a>
            </div>
        </div>
        <div style="padding: 20px; text-align: center; color: #999; font-size: 12px; background: #f5f5f5;">
            <p>&copy; ' . date('Y') . ' Fundi Marketplace. All rights reserved.</p>
        </div>
    </div>
    ';
    
    sendSMTPEmail($email, $subject, $content);
}
