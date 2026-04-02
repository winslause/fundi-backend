<?php
/**
 * Get Messages for a Conversation
 * GET /api/messages/get.php?user_id=X
 * 
 * Returns all messages between current user and another user
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS and send session header
enableCORS();
sendSessionHeader();

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    errorResponse('Method not allowed', 405);
}

try {
    // Check if user is logged in using session
    if (!isLoggedIn()) {
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $user = getCurrentUser();
    $currentUserId = $user['id'];
    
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
               receiver.profile_image as receiver_image,
               CASE 
                   WHEN m.sender_id = ? THEN receiver.name
                   ELSE sender.name
               END as other_user_name,
               CASE 
                   WHEN m.sender_id = ? THEN receiver.profile_image
                   ELSE sender.profile_image
               END as other_user_image,
               CASE 
                   WHEN m.sender_id = ? THEN receiver.role
                   ELSE sender.role
               END as other_user_role
        FROM messages m
        JOIN users sender ON m.sender_id = sender.id
        JOIN users receiver ON m.receiver_id = receiver.id
        WHERE (m.sender_id = ? AND m.receiver_id = ?)
           OR (m.sender_id = ? AND m.receiver_id = ?)
        ORDER BY m.created_at ASC
    ");
    
    $stmt->execute([$currentUserId, $currentUserId, $currentUserId, $currentUserId, $otherUserId, $otherUserId, $currentUserId]);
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
