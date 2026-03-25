<?php
/**
 * Quotations API Endpoint
 * Handles sending and managing quotations for accepted jobs
 * POST /api/messages/quotations.php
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

// Get request method
$method = $_SERVER['REQUEST_METHOD'];

try {
    // Check if user is logged in
    if (!isLoggedIn()) {
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $user = getCurrentUser();
    $userId = $user['id'];
    
    $db = getDB();
    
    if ($method === 'POST') {
        // Create a new quotation
        $data = json_decode(file_get_contents('php://input'), true);
        
        if (!isset($data['job_id'], $data['amount'], $data['description'])) {
            errorResponse('Missing required fields: job_id, amount, description');
        }
        
        $jobId = (int)$data['job_id'];
        $amount = floatval($data['amount']);
        $description = sanitize($data['description']);
        
        if ($amount <= 0) {
            errorResponse('Amount must be greater than 0');
        }
        
        // Verify the job exists and is assigned to this fundi
        $stmt = $db->prepare("
            SELECT j.*, u.name as client_name, u.email as client_email
            FROM jobs j
            JOIN users u ON j.client_id = u.id
            WHERE j.id = ? AND j.assigned_fundi_id = ?
        ");
        $stmt->execute([$jobId, $userId]);
        $job = $stmt->fetch();
        
        if (!$job) {
            errorResponse('Job not found or you are not assigned to this job');
        }
        
        if ($job['status'] !== 'in_progress') {
            errorResponse('Job is not in progress');
        }
        
        // Check if quotation already exists
        $stmt = $db->prepare("SELECT id FROM quotations WHERE job_id = ? AND fundi_id = ?");
        $stmt->execute([$jobId, $userId]);
        if ($stmt->fetch()) {
            errorResponse('You have already submitted a quotation for this job');
        }
        
        // Create quotation
        $uniqueId = 'quot_' . time() . '_' . bin2hex(random_bytes(4));
        
        $stmt = $db->prepare("
            INSERT INTO quotations (unique_id, job_id, fundi_id, amount, description)
            VALUES (?, ?, ?, ?, ?)
        ");
        $stmt->execute([$uniqueId, $jobId, $userId, $amount, $description]);
        
        $quotationId = $db->lastInsertId();
        
        // Create notification for client
        $notifId = 'notif_' . time() . '_' . bin2hex(random_bytes(4));
        $fundiName = $user['name'];
        $notifTitle = 'New Quotation from ' . $fundiName;
        $notifBody = 'KSh ' . number_format($amount, 0) . ' - ' . substr($description, 0, 50) . (strlen($description) > 50 ? '...' : '');
        
        $stmt = $db->prepare("
            INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type)
            VALUES (?, ?, ?, ?, ?, ?)
        ");
        $stmt->execute([$notifId, $job['client_id'], $notifTitle, $notifBody, $uniqueId, 'quotation']);
        
        successResponse([
            'quotation' => [
                'id' => $quotationId,
                'unique_id' => $uniqueId,
                'job_id' => $jobId,
                'fundi_id' => $userId,
                'amount' => $amount,
                'description' => $description,
                'status' => 'pending'
            ]
        ], 'Quotation submitted successfully');
        
    } elseif ($method === 'GET') {
        // Get quotations - for clients, get quotations for their jobs
        // For fundis, get quotations they've submitted
        
        $action = $_GET['action'] ?? 'list';
        
        if ($action === 'job') {
            // Get quotations for a specific job (for client)
            $jobId = $_GET['job_id'] ?? null;
            
            if (!$jobId) {
                errorResponse('job_id is required');
            }
            
            // Verify the job belongs to this user
            $stmt = $db->prepare("SELECT id FROM jobs WHERE id = ? AND client_id = ?");
            $stmt->execute([$jobId, $userId]);
            if (!$stmt->fetch()) {
                errorResponse('Job not found or access denied');
            }
            
            // Get quotations for this job
            $stmt = $db->prepare("
                SELECT q.*, u.name as fundi_name, u.profile_image as fundi_image,
                       u.rating as fundi_rating, u.phone as fundi_phone
                FROM quotations q
                JOIN users u ON q.fundi_id = u.id
                WHERE q.job_id = ?
                ORDER BY q.created_at DESC
            ");
            $stmt->execute([$jobId]);
            $quotations = $stmt->fetchAll();
            
            successResponse(['quotations' => $quotations]);
            
        } elseif ($action === 'my_quotations') {
            // Get quotations submitted by this fundi
            $stmt = $db->prepare("
                SELECT q.*, j.title as job_title, j.budget as job_budget
                FROM quotations q
                JOIN jobs j ON q.job_id = j.id
                WHERE q.fundi_id = ?
                ORDER BY q.created_at DESC
            ");
            $stmt->execute([$userId]);
            $quotations = $stmt->fetchAll();
            
            successResponse(['quotations' => $quotations]);
            
        } else {
            // Get all quotations for jobs owned by this user (for clients)
            $stmt = $db->prepare("
                SELECT q.*, j.title as job_title, j.budget as job_budget,
                       u.name as fundi_name, u.profile_image as fundi_image
                FROM quotations q
                JOIN jobs j ON q.job_id = j.id
                JOIN users u ON q.fundi_id = u.id
                WHERE j.client_id = ?
                ORDER BY q.created_at DESC
            ");
            $stmt->execute([$userId]);
            $quotations = $stmt->fetchAll();
            
            successResponse(['quotations' => $quotations]);
        }
        
    } elseif ($method === 'PUT') {
        // Accept or reject a quotation (client only)
        $data = json_decode(file_get_contents('php://input'), true);
        
        if (!isset($data['quotation_id'], $data['action'])) {
            errorResponse('Missing required fields: quotation_id, action');
        }
        
        $quotationId = (int)$data['quotation_id'];
        $action = $data['action'];
        
        if (!in_array($action, ['accept', 'reject'])) {
            errorResponse('Invalid action. Use accept or reject');
        }
        
        // Get quotation and verify ownership
        $stmt = $db->prepare("
            SELECT q.*, j.client_id, j.title as job_title
            FROM quotations q
            JOIN jobs j ON q.job_id = j.id
            WHERE q.id = ?
        ");
        $stmt->execute([$quotationId]);
        $quotation = $stmt->fetch();
        
        if (!$quotation) {
            errorResponse('Quotation not found');
        }
        
        if ($quotation['client_id'] != $userId) {
            errorResponse('Access denied');
        }
        
        $newStatus = $action === 'accept' ? 'accepted' : 'rejected';
        
        // Update quotation status
        $stmt = $db->prepare("
            UPDATE quotations SET status = ?, responded_at = NOW()
            WHERE id = ?
        ");
        $stmt->execute([$newStatus, $quotationId]);
        
        // If accepted, reject all other quotations for this job
        if ($action === 'accept') {
            $stmt = $db->prepare("
                UPDATE quotations SET status = 'rejected', responded_at = NOW()
                WHERE job_id = ? AND id != ?
            ");
            $stmt->execute([$quotation['job_id'], $quotationId]);
            
            // Update job status to in_progress if not already
            $stmt = $db->prepare("UPDATE jobs SET status = 'in_progress' WHERE id = ?");
            $stmt->execute([$quotation['job_id']]);
        }
        
        // Notify fundi
        $notifId = 'notif_' . time() . '_' . bin2hex(random_bytes(4));
        $statusText = $action === 'accept' ? 'accepted' : 'rejected';
        $notifTitle = 'Quotation ' . ucfirst($statusText);
        $notifBody = 'Your quotation for job "' . $quotation['job_title'] . '" has been ' . $statusText;
        
        $stmt = $db->prepare("
            INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type)
            VALUES (?, ?, ?, ?, ?, ?)
        ");
        $stmt->execute([$notifId, $quotation['fundi_id'], $notifTitle, $notifBody, $quotationId, 'quotation']);
        
        successResponse([
            'quotation' => [
                'id' => $quotationId,
                'status' => $newStatus
            ]
        ], 'Quotation ' . $statusText . ' successfully');
        
    } else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Database error: ' . $e->getMessage(), 500);
}
