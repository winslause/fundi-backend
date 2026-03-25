<?php
/**
 * Fundi Jobs API Endpoint
 * Handles job management for fundis (mark complete, etc)
 * POST /api/fundi/jobs.php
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
        
        $action = $input['action'] ?? '';
        $jobId = intval($input['job_id'] ?? 0);
        
        if (empty($action) || empty($jobId)) {
            errorResponse('Job ID and action are required');
        }
        
        // Get job details
        $stmt = $db->prepare("SELECT * FROM jobs WHERE id = ? AND assigned_fundi_id = ?");
        $stmt->execute([$jobId, $userId]);
        $job = $stmt->fetch();
        
        if (!$job) {
            errorResponse('Job not found or not assigned to you');
        }
        
        if ($action === 'complete') {
            // Mark job as completed
            $stmt = $db->prepare("UPDATE jobs SET status = 'completed' WHERE id = ?");
            $stmt->execute([$jobId]);
            
            // Update fundi's jobs completed count and earnings
            $stmt = $db->prepare("
                UPDATE users 
                SET jobs_completed = jobs_completed + 1, 
                    earnings = earnings + ? 
                WHERE id = ?
            ");
            $stmt->execute([$job['budget'], $userId]);
            
            // Update client's total spent
            $stmt = $db->prepare("UPDATE clients SET total_spent = total_spent + ? WHERE user_id = ?");
            $stmt->execute([$job['budget'], $job['client_id']]);
            
            // Create notification for client to leave review
            $notifId = generateUniqueId('notif');
            $stmt = $db->prepare("
                INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type)
                VALUES (?, ?, ?, ?, ?, 'review')
            ");
            $stmt->execute([
                $notifId,
                $job['client_id'],
                'Job Completed',
                'Your job "' . $job['title'] . '" has been marked as complete. Please leave a review.',
                $jobId,
                'review'
            ]);
            
            successResponse([
                'job' => [
                    'id' => $jobId,
                    'status' => 'completed'
                ]
            ], 'Job marked as completed');
            
        } else {
            errorResponse('Invalid action');
        }
        
    } else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Database error: ' . $e->getMessage(), 500);
}

