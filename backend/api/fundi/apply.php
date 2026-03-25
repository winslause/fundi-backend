<?php
/**
 * Fundi Apply API Endpoint
 * Handles job applications for fundis
 * POST /api/fundi/apply.php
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

$method = $_SERVER['REQUEST_METHOD'];

try {
    // Check if user is logged in
    if (!isLoggedIn()) {
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $user = getCurrentUser();
    $userId = $user['id'];
    
    // Verify user is a fundi
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $userData = $stmt->fetch();
    
    if (!$userData || $userData['role'] !== 'fundi') {
        errorResponse('Access denied. Fundi account required', 403);
    }
    
    if ($method === 'POST') {
        // Get JSON input
        $input = json_decode(file_get_contents('php://input'), true);
        
        if (!$input) {
            errorResponse('Invalid input');
        }
        
        $jobId = intval($input['job_id'] ?? 0);
        $proposedBid = floatval($input['proposed_bid'] ?? 0);
        $coverLetter = sanitize($input['cover_letter'] ?? '');
        
        // Validate required fields
        if (empty($jobId) || empty($proposedBid) || empty($coverLetter)) {
            errorResponse('All fields are required');
        }
        
        // Check if job exists and is open
        $stmt = $db->prepare("SELECT * FROM jobs WHERE id = ? AND status = 'open'");
        $stmt->execute([$jobId]);
        $job = $stmt->fetch();
        
        if (!$job) {
            errorResponse('Job not found or is no longer available');
        }
        
        // Check if already applied
        $stmt = $db->prepare("SELECT id FROM job_applications WHERE job_id = ? AND fundi_id = ?");
        $stmt->execute([$jobId, $userId]);
        if ($stmt->fetch()) {
            errorResponse('You have already applied for this job');
        }
        
        // Create application
        $uniqueId = generateUniqueId('app');
        
        $stmt = $db->prepare("
            INSERT INTO job_applications (unique_id, job_id, fundi_id, proposed_bid, cover_letter, status)
            VALUES (?, ?, ?, ?, ?, 'pending')
        ");
        $stmt->execute([$uniqueId, $jobId, $userId, $proposedBid, $coverLetter]);
        
        $applicationId = $db->lastInsertId();
        
        // Update job applications count
        $stmt = $db->prepare("UPDATE jobs SET applications_count = applications_count + 1 WHERE id = ?");
        $stmt->execute([$jobId]);
        
        // Create notification for client
        $notifId = generateUniqueId('notif');
        $stmt = $db->prepare("
            INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type)
            VALUES (?, ?, ?, ?, ?, 'application')
        ");
        $stmt->execute([
            $notifId,
            $job['client_id'],
            'New Application',
            $user['name'] . ' has applied for your job: ' . $job['title'],
            $uniqueId,
            'application'
        ]);
        
        successResponse([
            'application' => [
                'id' => $applicationId,
                'unique_id' => $uniqueId,
                'job_id' => $jobId,
                'proposed_bid' => $proposedBid,
                'cover_letter' => $coverLetter,
                'status' => 'pending'
            ]
        ], 'Application submitted successfully');
        
    } else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Database error: ' . $e->getMessage(), 500);
}
