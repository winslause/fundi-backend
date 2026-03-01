<?php
/**
 * User Status API Endpoints
 * Handles online status for users
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

try {
    // Get user from token
    $headers = getallheaders();
    $token = $headers['Authorization'] ?? $headers['authorization'] ?? null;
    
    if (!$token) {
        errorResponse('Authorization token required', 401);
    }
    
    // Decode token
    $token = str_replace('Bearer ', '', $token);
    $tokenData = json_decode(base64_decode($token), true);
    
    if (!$tokenData || !isset($tokenData['user_id'])) {
        errorResponse('Invalid token', 401);
    }
    
    $userId = $tokenData['user_id'];
    $db = getDB();
    
    // Handle different request methods
    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        // Update online status
        $data = getJsonInput();
        $isOnline = isset($data['is_online']) ? (bool)$data['is_online'] : true;
        
        // Insert or update session
        $stmt = $db->prepare("
            INSERT INTO user_sessions (user_id, is_online, last_seen)
            VALUES (?, ?, NOW())
            ON DUPLICATE KEY UPDATE is_online = ?, last_seen = NOW()
        ");
        $stmt->execute([$userId, $isOnline, $isOnline]);
        
        successResponse(['is_online' => $isOnline], 'Status updated');
        
    } elseif ($_SERVER['REQUEST_METHOD'] === 'GET') {
        // Get online status for specific users
        $userIds = $_GET['user_ids'] ?? '';
        
        if (empty($userIds)) {
            // Get all online users
            $stmt = $db->query("
                SELECT us.user_id, us.is_online, us.last_seen, u.name, u.role
                FROM user_sessions us
                JOIN users u ON us.user_id = u.id
                WHERE us.is_online = TRUE
            ");
            $onlineUsers = $stmt->fetchAll();
            
            successResponse(['online_users' => $onlineUsers]);
        } else {
            // Get status for specific users
            $userIdArray = explode(',', $userIds);
            $placeholders = implode(',', array_fill(0, count($userIdArray), '?'));
            
            $stmt = $db->prepare("
                SELECT us.user_id, us.is_online, us.last_seen, u.name
                FROM user_sessions us
                JOIN users u ON us.user_id = u.id
                WHERE us.user_id IN ($placeholders)
            ");
            $stmt->execute($userIdArray);
            $statuses = $stmt->fetchAll();
            
            // Create associative array
            $result = [];
            foreach ($statuses as $status) {
                $result[$status['user_id']] = [
                    'is_online' => (bool)$status['is_online'],
                    'last_seen' => $status['last_seen']
                ];
            }
            
            successResponse(['statuses' => $result]);
        }
        
    } else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Error: ' . $e->getMessage(), 500);
}
