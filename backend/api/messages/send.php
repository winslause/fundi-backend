<?php
/**
 * Send Message API Endpoint
 * POST /api/messages/send.php
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS and send session header
enableCORS();
sendSessionHeader();

// Handle preflight requests
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    echo json_encode(['success' => false, 'error' => 'Method not allowed']);
    exit;
}

try {
    // Check if user is logged in using session
    if (!isLoggedIn()) {
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $user = getCurrentUser();
    $senderId = $user['id'];
    
    if (!$senderId) {
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $data = json_decode(file_get_contents('php://input'), true);
    
    if (!$data || !isset($data['receiver_id'], $data['content'])) {
        errorResponse('Missing receiver_id or content');
    }
    
    $receiverId = (int)$data['receiver_id'];
    $content = sanitize($data['content']);
    $jobIdInput = isset($data['job_id']) ? $data['job_id'] : null;
    $jobId = null;
    
    if (empty(trim($content))) {
        errorResponse('Message content cannot be empty');
    }
    
    // Get database connection
    $db = getDB();
    
    // Convert unique_id to numeric id if needed
    if ($jobIdInput !== null && $jobIdInput !== '') {
        // Check if it's a numeric id or unique_id
        if (is_numeric($jobIdInput)) {
            // Verify the numeric job_id exists in database
            $stmt = $db->prepare("SELECT id FROM jobs WHERE id = ?");
            $stmt->execute([(int)$jobIdInput]);
            $job = $stmt->fetch();
            
            if ($job) {
                $jobId = (int)$job['id'];
            } else {
                // Job not found, set to null to avoid foreign key constraint
                $jobId = null;
            }
        } else {
            // It's a unique_id, look up the numeric id
            $stmt = $db->prepare("SELECT id FROM jobs WHERE unique_id = ?");
            $stmt->execute([$jobIdInput]);
            $job = $stmt->fetch();
            
            if ($job) {
                $jobId = (int)$job['id'];
            } else {
                // Job not found, set to null to avoid foreign key constraint
                $jobId = null;
            }
        }
    }
    
    // Verify receiver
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
    
    // Final validation: if job_id is set, verify it exists right before insert
    // This prevents foreign key constraint errors if job was deleted between validation and insert
    if ($jobId !== null) {
        $stmt = $db->prepare("SELECT id FROM jobs WHERE id = ?");
        $stmt->execute([$jobId]);
        $jobExists = $stmt->fetch();
        
        if (!$jobExists) {
            // Job doesn't exist, set to null to avoid foreign key constraint
            $jobId = null;
        }
    }
    
    // Insert message
    $uniqueId = 'msg_' . time() . '_' . bin2hex(random_bytes(4));
    
    $stmt = $db->prepare("INSERT INTO messages (unique_id, sender_id, receiver_id, content, job_id) VALUES (?, ?, ?, ?, ?)");
    $stmt->execute([$uniqueId, $senderId, $receiverId, $content, $jobId]);
    
    $messageId = $db->lastInsertId();
    
    // Create notification
    $notifId = 'notif_' . time() . '_' . bin2hex(random_bytes(4));
    $notifTitle = 'New Message from ' . $sender['name'];
    $notifBody = substr($content, 0, 100) . (strlen($content) > 100 ? '...' : '');
    
    $stmt = $db->prepare("INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type) VALUES (?, ?, ?, ?, ?, ?)");
    $stmt->execute([$notifId, $receiverId, $notifTitle, $notifBody, $messageId, 'message']);
    
    // Send email notification
    sendMessageNotification($receiver['email'], $receiver['name'], $sender['name'], $content);
    
    successResponse([
        'message' => [
            'id' => $messageId,
            'unique_id' => $uniqueId,
            'sender_id' => $senderId,
            'receiver_id' => $receiverId,
            'content' => $content,
            'job_id' => $jobId
        ]
    ], 'Message sent successfully');

} catch (Exception $e) {
    errorResponse($e->getMessage());
}

function sendMessageNotification($email, $name, $senderName, $message) {
    require_once dirname(__DIR__, 2) . '/mailer.php';
    
    $subject = 'New Message from ' . $senderName . ' - Fundi Marketplace';
    
    $content = '
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <div style="background: linear-gradient(135deg, #B87333, #CD7F32); padding: 30px; text-align: center;">
            <h1 style="color: white; margin: 0;">New Message</h1>
        </div>
        <div style="padding: 30px; background: #f9f9f9;">
            <h2 style="color: #333;">Hi ' . $name . ',</h2>
            <p style="color: #666; line-height: 1.6;">You have received a new message from <strong>' . $senderName . '</strong>.</p>
            
            <div style="background: white; padding: 20px; border-left: 4px solid #B87333; margin: 20px 0;">
                <p style="margin: 0; color: #333;"><strong>Message:</strong></p>
                <p style="margin: 10px 0 0 0; color: #666;">' . nl2br(htmlspecialchars($message)) . '</p>
            </div>
            
            <p style="color: #666;">Log in to your account to view and respond to this message.</p>
            
            <div style="text-align: center; margin: 30px 0;">
                <a href="https://fundi-marketplace.com" style="display: inline-block; padding: 12px 30px; background: #B87333; color: white; text-decoration: none; border-radius: 5px;">View Message</a>
            </div>
        </div>
        <div style="padding: 20px; text-align: center; color: #999; font-size: 12px; background: #f5f5f5;">
            <p>&copy; ' . date('Y') . ' Fundi Marketplace. All rights reserved.</p>
        </div>
    </div>
    ';
    
    @sendSMTPEmail($email, $subject, $content);
}
