<?php
/**
 * Messages API - Get Conversations
 * GET /api/messages/conversations.php
 * 
 * Returns chat conversations for the logged-in user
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
    
    $userId = $tokenData['user_id'];
    $db = getDB();
    
    // Get all unique conversations
    $stmt = $db->prepare("
        SELECT 
            CASE 
                WHEN m.sender_id = ? THEN m.receiver_id 
                ELSE m.sender_id 
            END as other_user_id,
            u.name as other_user_name,
            u.profile_image as other_user_image,
            u.role as other_user_role,
            (SELECT content FROM messages 
             WHERE (sender_id = ? AND receiver_id = u.id) 
                OR (sender_id = u.id AND receiver_id = ?) 
             ORDER BY created_at DESC LIMIT 1) as last_message,
            (SELECT created_at FROM messages 
             WHERE (sender_id = ? AND receiver_id = u.id) 
                OR (sender_id = u.id AND receiver_id = ?) 
             ORDER BY created_at DESC LIMIT 1) as last_message_time,
            (SELECT COUNT(*) FROM messages 
             WHERE sender_id = u.id AND receiver_id = ? AND is_read = 0) as unread_count,
            (SELECT is_online FROM user_sessions WHERE user_id = u.id) as is_online
        FROM messages m
        JOIN users u ON u.id = CASE 
            WHEN m.sender_id = ? THEN m.receiver_id 
            ELSE m.sender_id 
        END
        WHERE m.sender_id = ? OR m.receiver_id = ?
        GROUP BY other_user_id
        ORDER BY last_message_time DESC
    ");
    
    $stmt->execute([
        $userId, $userId, $userId, $userId, $userId, $userId, 
        $userId, $userId, $userId
    ]);
    
    $conversations = $stmt->fetchAll();
    
    // Format conversations
    foreach ($conversations as &$conv) {
        $conv['unread_count'] = (int)$conv['unread_count'];
        $conv['is_online'] = (bool)$conv['is_online'];
    }
    
    successResponse(['conversations' => $conversations]);
    
} catch (PDOException $e) {
    errorResponse('Error: ' . $e->getMessage(), 500);
}
