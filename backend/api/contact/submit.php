<?php
/**
 * Contact Us API
 * Handles contact form submissions
 * Saves to notifications table AND sends email to admin
 */

header('Content-Type: application/json');
require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/email.php';

$method = $_SERVER['REQUEST_METHOD'];

if ($method !== 'POST') {
    echo json_encode([
        'success' => false,
        'message' => 'Invalid request method'
    ]);
    exit;
}

$input = json_decode(file_get_contents('php://input'), true);

$name = trim($input['name'] ?? '');
$email = trim($input['email'] ?? '');
$phone = trim($input['phone'] ?? '');
$subject = trim($input['subject'] ?? '');
$message = trim($input['message'] ?? '');

// Validation
if (empty($name) || empty($email) || empty($message)) {
    echo json_encode([
        'success' => false,
        'message' => 'Name, email, and message are required'
    ]);
    exit;
}

if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    echo json_encode([
        'success' => false,
        'message' => 'Invalid email address'
    ]);
    exit;
}

try {
    $db = Database::getInstance()->getConnection();
    
    // Get admin user ID
    $adminStmt = $db->prepare("SELECT id FROM users WHERE role = 'admin' LIMIT 1");
    $adminStmt->execute();
    $admin = $adminStmt->fetch(PDO::FETCH_ASSOC);
    
    $notificationSaved = false;
    
    if ($admin) {
        // Save to notifications table
        $uniqueId = 'notif_' . uniqid();
        $insertStmt = $db->prepare("
            INSERT INTO notifications (unique_id, user_id, title, body, action_type, is_read)
            VALUES (?, ?, ?, ?, 'contact', FALSE)
        ");
        
        $title = "New Contact Form: " . ($subject ?: 'No Subject');
        $body = "From: $name\nEmail: $email\nPhone: $phone\n\nMessage:\n$message";
        
        $insertStmt->execute([$uniqueId, $admin['id'], $title, $body]);
        $notificationSaved = true;
    }
    
    // Send email to admin
    $adminEmail = 'admin@fundimarketplace.com';
    $emailSubject = "New Contact Form Submission: " . ($subject ?: 'No Subject');
    $emailBody = "
        <h2>New Contact Form Submission</h2>
        <p><strong>Name:</strong> $name</p>
        <p><strong>Email:</strong> $email</p>
        <p><strong>Phone:</strong> " . ($phone ?: 'Not provided') . "</p>
        <p><strong>Subject:</strong> " . ($subject ?: 'No Subject') . "</p>
        <hr>
        <p><strong>Message:</strong></p>
        <p>" . nl2br(htmlspecialchars($message)) . "</p>
    ";
    
    $emailService = EmailService::getInstance();
    $emailSent = $emailService->sendEmail($adminEmail, 'Admin', $emailSubject, $emailBody);
    
    echo json_encode([
        'success' => true,
        'message' => 'Thank you for contacting us! We will get back to you soon.',
        'data' => [
            'notification_saved' => $notificationSaved,
            'email_sent' => $emailSent
        ]
    ]);
    
} catch (Exception $e) {
    echo json_encode([
        'success' => false,
        'message' => 'Error submitting contact form: ' . $e->getMessage()
    ]);
}
