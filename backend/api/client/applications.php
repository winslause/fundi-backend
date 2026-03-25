<?php
/**
 * Client Applications API Endpoint
 * Handles accepting/rejecting applications for clients
 * POST /api/client/applications.php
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
    
    // Verify user is a client
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $userData = $stmt->fetch();
    
    if (!$userData || $userData['role'] !== 'client') {
        errorResponse('Access denied. Client account required', 403);
    }
    
    if ($method === 'POST') {
        // Get JSON input
        $input = json_decode(file_get_contents('php://input'), true);
        
        if (!$input) {
            errorResponse('Invalid input');
        }
        
        $action = $input['action'] ?? '';
        $applicationId = intval($input['application_id'] ?? 0);
        
        if (empty($action) || empty($applicationId)) {
            errorResponse('Application ID and action are required');
        }
        
        // Get application details
        $stmt = $db->prepare("
            SELECT ja.*, j.client_id, j.title as job_title, j.budget as job_budget, u.name as fundi_name, u.email as fundi_email
            FROM job_applications ja
            JOIN jobs j ON ja.job_id = j.id
            JOIN users u ON ja.fundi_id = u.id
            WHERE ja.id = ?
        ");
        $stmt->execute([$applicationId]);
        $application = $stmt->fetch();
        
        if (!$application) {
            errorResponse('Application not found');
        }
        
        // Verify the client owns this job
        if ($application['client_id'] != $userId) {
            errorResponse('Access denied');
        }
        
        if ($action === 'accept') {
            // Accept the application
            $stmt = $db->prepare("
                UPDATE job_applications 
                SET status = 'accepted', responded_at = NOW() 
                WHERE id = ?
            ");
            $stmt->execute([$applicationId]);
            
            // Update job status and assigned fundi
            $stmt = $db->prepare("
                UPDATE jobs 
                SET status = 'in_progress', assigned_fundi_id = ? 
                WHERE id = ?
            ");
            $stmt->execute([$application['fundi_id'], $application['job_id']]);
            
            // Reject all other applications for this job
            $stmt = $db->prepare("
                UPDATE job_applications 
                SET status = 'rejected', responded_at = NOW() 
                WHERE job_id = ? AND id != ?
            ");
            $stmt->execute([$application['job_id'], $applicationId]);
            
            // Create notification for fundi
            $notifId = generateUniqueId('notif');
            $stmt = $db->prepare("
                INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type)
                VALUES (?, ?, ?, ?, ?, 'job')
            ");
            $stmt->execute([
                $notifId,
                $application['fundi_id'],
                'Application Accepted',
                'Your application for "' . $application['job_title'] . '" has been accepted!',
                $application['job_id'],
                'job'
            ]);
            
            successResponse([
                'application' => [
                    'id' => $applicationId,
                    'status' => 'accepted'
                ]
            ], 'Application accepted successfully');
            
        } elseif ($action === 'reject') {
            // Reject the application
            $stmt = $db->prepare("
                UPDATE job_applications 
                SET status = 'rejected', responded_at = NOW() 
                WHERE id = ?
            ");
            $stmt->execute([$applicationId]);
            
            // Create notification for fundi
            $notifId = generateUniqueId('notif');
            $stmt = $db->prepare("
                INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type)
                VALUES (?, ?, ?, ?, ?, 'application')
            ");
            $stmt->execute([
                $notifId,
                $application['fundi_id'],
                'Application Not Selected',
                'Your application for "' . $application['job_title'] . '" was not selected.',
                $application['job_id'],
                'application'
            ]);
            
            successResponse([
                'application' => [
                    'id' => $applicationId,
                    'status' => 'rejected'
                ]
            ], 'Application rejected');
            
        } else {
            errorResponse('Invalid action');
        }
        
    } else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Database error: ' . $e->getMessage(), 500);
}
