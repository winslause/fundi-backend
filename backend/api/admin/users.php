<?php
/**
 * Admin User Management API
 * GET /api/admin/users.php - List all users
 * POST /api/admin/users.php - Create user
 * PUT /api/admin/users.php - Update user
 * DELETE /api/admin/users.php - Delete user
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';
require_once dirname(__DIR__, 2) . '/config/email.php';

enableCORS();

// Send session header for Flutter Web compatibility
sendSessionHeader();

try {
    // Debug: Log what's received
    $debugInfo = [
        'cookies' => $_COOKIE,
        'session' => isset($_SESSION) ? $_SESSION : 'no session',
        'session_status' => session_status(),
        'session_id' => session_id()
    ];
    
    // Verify admin - support both session and token authentication
    $headers = getallheaders();
    $token = $headers['Authorization'] ?? $headers['authorization'] ?? null;
    
    $userId = null;
    
    // Try token-based authentication first
    if ($token) {
        $token = str_replace('Bearer ', '', $token);
        $tokenData = json_decode(base64_decode($token), true);
        if ($tokenData && isset($tokenData['user_id'])) {
            $userId = $tokenData['user_id'];
        }
    }
    
    // Try session-based authentication (session already started in helpers.php with correct ID)
    if (!$userId && isset($_SESSION['user_id'])) {
        $userId = $_SESSION['user_id'];
    }
    
    if (!$userId) {
        // Return debug info with error
        errorResponse('Authorization required. Debug: ' . json_encode($debugInfo), 401);
    }
    
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $user = $stmt->fetch();
    
    if (!$user || $user['role'] !== 'admin') {
        errorResponse('Access denied. Admin only', 403);
    }
    
    $method = $_SERVER['REQUEST_METHOD'];
    
    // GET - List users
    if ($method === 'GET') {
        $role = $_GET['role'] ?? null;
        $search = $_GET['search'] ?? null;
        $status = $_GET['status'] ?? null;
        $limit = isset($_GET['limit']) ? (int)$_GET['limit'] : 50;
        $offset = isset($_GET['offset']) ? (int)$_GET['offset'] : 0;
        
        $sql = "SELECT * FROM users WHERE 1=1";
        $params = [];
        
        if ($role) {
            $sql .= " AND role = ?";
            $params[] = $role;
        }
        
        if ($search) {
            $sql .= " AND (name LIKE ? OR email LIKE ? OR phone LIKE ?)";
            $searchTerm = "%{$search}%";
            $params[] = $searchTerm;
            $params[] = $searchTerm;
            $params[] = $searchTerm;
        }
        
        if ($status === 'verified') {
            $sql .= " AND is_verified = 1";
        } elseif ($status === 'unverified') {
            $sql .= " AND is_verified = 0";
        }
        
        $sql .= " ORDER BY created_at DESC LIMIT ? OFFSET ?";
        $params[] = $limit;
        $params[] = $offset;
        
        $stmt = $db->prepare($sql);
        $stmt->execute($params);
        $users = $stmt->fetchAll();
        
        // Remove passwords
        foreach ($users as &$u) {
            unset($u['password']);
        }
        
        successResponse(['users' => $users, 'count' => count($users)]);
    }
    
    // POST - Create user
    elseif ($method === 'POST') {
        $data = getJsonInput();
        validateRequired($data, ['name', 'email', 'phone', 'password', 'role']);
        
        $name = sanitize($data['name']);
        $email = strtolower(sanitize($data['email']));
        $phone = sanitize($data['phone']);
        $role = sanitize($data['role']);
        $password = $data['password'];
        
        if (!in_array($role, ['client', 'fundi', 'admin'])) {
            errorResponse('Invalid role');
        }
        
        // Check if email exists
        $stmt = $db->prepare("SELECT id FROM users WHERE email = ?");
        $stmt->execute([$email]);
        if ($stmt->fetch()) {
            errorResponse('Email already exists');
        }
        
        $uniqueId = generateUniqueId($role);
        $hashedPassword = hashPassword($password);
        
        $db->beginTransaction();
        
        $stmt = $db->prepare("
            INSERT INTO users (unique_id, name, email, phone, password, role, is_verified)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        ");
        $isVerified = $role === 'admin' ? 1 : 0;
        $stmt->execute([$uniqueId, $name, $email, $phone, $hashedPassword, $role, $isVerified]);
        
        $newUserId = $db->lastInsertId();
        
        // If client, add to clients table
        if ($role === 'client') {
            $stmt = $db->prepare("INSERT INTO clients (user_id) VALUES (?)");
            $stmt->execute([$newUserId]);
        }
        
        $db->commit();
        
        // Send welcome email
        $emailService = getEmailService();
        $emailService->sendWelcomeEmail([
            'name' => $name,
            'email' => $email,
            'role' => $role
        ]);
        
        successResponse(['user_id' => $newUserId], 'User created successfully');
    }
    
    // PUT - Update user
    elseif ($method === 'PUT') {
        $data = getJsonInput();
        validateRequired($data, ['user_id']);
        
        $userId = (int)$data['user_id'];
        $updates = [];
        $params = [];
        
        $allowedFields = ['name', 'phone', 'location', 'is_verified', 'is_featured', 'is_available'];
        
        foreach ($allowedFields as $field) {
            if (isset($data[$field])) {
                $updates[] = "$field = ?";
                $params[] = $data[$field];
            }
        }
        
        if (empty($updates)) {
            errorResponse('No fields to update');
        }
        
        $params[] = $userId;
        
        $sql = "UPDATE users SET " . implode(', ', $updates) . " WHERE id = ?";
        $stmt = $db->prepare($sql);
        $stmt->execute($params);
        
        successResponse(null, 'User updated successfully');
    }
    
    // DELETE - Delete user
    elseif ($method === 'DELETE') {
        // Support user_id in query string or JSON body
        $userId = $_GET['user_id'] ?? null;
        
        if (!$userId) {
            $data = getJsonInput();
            validateRequired($data, ['user_id']);
            $userId = (int)$data['user_id'];
        } else {
            $userId = (int)$userId;
        }
        
        // Don't allow deleting self
        if ($userId == $_SESSION['user_id']) {
            errorResponse('Cannot delete your own account');
        }
        
        $stmt = $db->prepare("DELETE FROM users WHERE id = ?");
        $stmt->execute([$userId]);
        
        successResponse(null, 'User deleted successfully');
    }
    
    else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    if (isset($db)) $db->rollBack();
    errorResponse('Error: ' . $e->getMessage(), 500);
}
