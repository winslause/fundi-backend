<?php
/**
 * Signup API Endpoint
 * POST /api/auth/signup.php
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
    validateRequired($data, ['name', 'email', 'phone', 'password', 'role']);
    
    $name = sanitize($data['name']);
    $email = strtolower(sanitize($data['email']));
    $phone = sanitize($data['phone']);
    $password = $data['password'];
    $role = sanitize($data['role']);
    
    // Validate role
    if (!in_array($role, ['client', 'fundi'])) {
        errorResponse('Invalid role. Must be client or fundi');
    }
    
    // Validate email format
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        errorResponse('Invalid email format');
    }
    
    // Validate password length
    if (strlen($password) < 6) {
        errorResponse('Password must be at least 6 characters');
    }
    
    $db = getDB();
    
    // Check if email already exists
    $stmt = $db->prepare("SELECT id FROM users WHERE email = ?");
    $stmt->execute([$email]);
    
    if ($stmt->fetch()) {
        errorResponse('Email already registered');
    }
    
    // Generate unique ID
    $uniqueId = generateUniqueId($role);
    
    // Hash password
    $hashedPassword = hashPassword($password);
    
    // Insert user
    $db->beginTransaction();
    
    $stmt = $db->prepare("
        INSERT INTO users (unique_id, name, email, phone, password, role, is_verified) 
        VALUES (?, ?, ?, ?, ?, ?, ?)
    ");
    
    $isVerified = $role === 'admin' ? 1 : 0;
    $stmt->execute([$uniqueId, $name, $email, $phone, $hashedPassword, $role, $isVerified]);
    
    $userId = $db->lastInsertId();
    
    // If client, insert into clients table
    if ($role === 'client') {
        $stmt = $db->prepare("INSERT INTO clients (user_id) VALUES (?)");
        $stmt->execute([$userId]);
    }
    
    $db->commit();
    
    // Generate simple token (in production, use JWT)
    $token = base64_encode(json_encode([
        'user_id' => $userId,
        'email' => $email,
        'role' => $role,
        'exp' => time() + (7 * 24 * 60 * 60) // 7 days
    ]));
    
    // Return user data
    successResponse([
        'user' => [
            'id' => $userId,
            'unique_id' => $uniqueId,
            'name' => $name,
            'email' => $email,
            'phone' => $phone,
            'role' => $role,
            'is_verified' => (bool)$isVerified
        ],
        'token' => $token
    ], 'Registration successful');
    
} catch (PDOException $e) {
    if (isset($db)) {
        $db->rollBack();
    }
    errorResponse('Registration failed: ' . $e->getMessage(), 500);
}
