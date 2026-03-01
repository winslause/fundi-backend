<?php
/**
 * Get Messages for a Conversation
 * GET /api/messages/get.php?user_id=X
 * 
 * Returns all messages between current user and another user
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    errorResponse('Method not allowed', 405);
}

try {
    // Get user from token
    $headers = getallheaders();
    $token = $headers['Authorization'] ?? $headers['authorization'] ?? null;
    
    if (!$token) {
        errorResponse('Authorization token required', 401);
    }
    
    $token = str_replace('Bearer ', '', $token);
    $tokenData = json_decode(base64_decode($token), true);
    
    if (!$tokenData || !isset($tokenData['user_id'])) {
        errorResponse('Invalid token', 401);
    }
    
    $currentUserId = $tokenData['user_id'];
    $otherUserId = $_GET['user_id'] ?? '';
    
    if (empty($otherUserId)) {
        errorResponse('User ID required');
    }
    
    $db = getDB();
    
    // Get all messages between the two users
    $stmt = $db->prepare("
        SELECT m.*, 
               sender.name as sender_name, 
               sender.profile_image as sender_image,
               receiver.name as receiver_name,
               receiver.profile_image as receiver_image
        FROM messages m
        JOIN users sender ON m.sender_id = sender.id
        JOIN users receiver ON m.receiver_id = receiver.id
        WHERE (m.sender_id = ? AND m.receiver_id = ?)
           OR (m.sender_id = ? AND m.receiver_id = ?)
        ORDER BY m.created_at ASC
    ");
    
    $stmt->execute([$currentUserId, $otherUserId, $otherUserId, $currentUserId]);
    $messages = $stmt->fetchAll();
    
    // Mark messages as read
    $stmt = $db->prepare("
        UPDATE messages 
        SET is_read = 1 
        WHERE sender_id = ? AND receiver_id = ? AND is_read = 0
    ");
    $stmt->execute([$otherUserId, $currentUserId]);
    
    // Get other user's info
    $stmt = $db->prepare("
        SELECT id, name, email, profile_image, role,
               (SELECT is_online FROM user_sessions WHERE user_id = users.id) as is_online
        FROM users WHERE id = ?
    ");
    $stmt->execute([$otherUserId]);
    $otherUser = $stmt->fetch();
    
    successResponse([
        'messages' => $messages,
        'other_user' => $otherUser
    ]);
    
} catch (PDOException $e) {
    errorResponse('Error: ' . $e->getMessage(), 500);
}
