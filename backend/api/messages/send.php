<?php
/**
 * Send Message API Endpoint
 * POST /api/messages/send.php
 * 
 * Sends a message and triggers email notification to recipient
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
    
    $senderId = $tokenData['user_id'];
    
    // Get input data
    $data = getJsonInput();
    
    // Validate required fields
    validateRequired($data, ['receiver_id', 'content']);
    
    $receiverId = (int)$data['receiver_id'];
    $content = sanitize($data['content']);
    $jobId = isset($data['job_id']) ? (int)$data['job_id'] : null;
    
    // Validate content
    if (empty(trim($content))) {
        errorResponse('Message content cannot be empty');
    }
    
    $db = getDB();
    
    // Verify receiver exists
    $stmt = $db->prepare("SELECT id, name, email, role FROM users WHERE id = ?");
    $stmt->execute([$receiverId]);
    $receiver = $stmt->fetch();
    
    if (!$receiver) {
        errorResponse('Recipient not found');
    }
    
    // Verify sender
    $stmt = $db->prepare("SELECT id, name, email, role FROM users WHERE id = ?");
    $stmt->execute([$senderId]);
    $sender = $stmt->fetch();
    
    if (!$sender) {
        errorResponse('Sender not found');
    }
    
    // Insert message
    $uniqueId = generateUniqueId('msg');
    
    $stmt = $db->prepare("
        INSERT INTO messages (unique_id, sender_id, receiver_id, content, job_id)
        VALUES (?, ?, ?, ?, ?)
    ");
    $stmt->execute([$uniqueId, $senderId, $receiverId, $content, $jobId]);
    
    $messageId = $db->lastInsertId();
    
    // Create notification in database
    $notifId = generateUniqueId('notif');
    $notifTitle = 'New Message from ' . $sender['name'];
    $notifBody = substr($content, 0, 100) . (strlen($content) > 100 ? '...' : '');
    
    $stmt = $db->prepare("
        INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type)
        VALUES (?, ?, ?, ?, ?, ?)
    ");
    $stmt->execute([$notifId, $receiverId, $notifTitle, $notifBody, $messageId, 'message']);
    
    // Send email notification to receiver
    $emailService = getEmailService();
    
    $receiverData = [
        'name' => $receiver['name'],
        'email' => $receiver['email']
    ];
    
    $senderData = [
        'name' => $sender['name'],
        'role' => $sender['role']
    ];
    
    // Send email asynchronously (don't wait for response)
    $emailService->sendMessageNotification($receiverData, $senderData, $content);
    
    // Get the inserted message for response
    $stmt = $db->prepare("SELECT * FROM messages WHERE id = ?");
    $stmt->execute([$messageId]);
    $message = $stmt->fetch();
    
    successResponse([
        'message' => $message
    ], 'Message sent successfully');
    
} catch (PDOException $e) {
    if (isset($db)) {
        $db->rollBack();
    }
    errorResponse('Failed to send message: ' . $e->getMessage(), 500);
}
