<?php
/**
 * Fundi Apply API Endpoint - FIXED VERSION
 * Handles job applications for fundis
 * POST /api/fundi/apply.php
 * 
 * FIXES:
 * - Added explicit transaction handling (BEGIN/COMMIT)
 * - Added better error logging
 * - Added verification after INSERT
 * - Added rollback on failure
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
    // Debug: Log all incoming data
    error_log('Apply API: ====== NEW REQUEST ======');
    error_log('Apply API: Method: ' . $_SERVER['REQUEST_METHOD']);
    error_log('Apply API: Session ID: ' . session_id());
    error_log('Apply API: Session data: ' . json_encode($_SESSION));
    error_log('Apply API: Cookies: ' . json_encode($_COOKIE));
    error_log('Apply API: HTTP_X_SESSION_ID: ' . ($_SERVER['HTTP_X_SESSION_ID'] ?? 'not set'));
    
    // Check if user is logged in
    if (!isLoggedIn()) {
        error_log('Apply API: ERROR - User not logged in!');
        error_log('Apply API: Session status: ' . session_status());
        error_log('Apply API: Session ID: ' . session_id());
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $user = getCurrentUser();
    $userId = $user['id'];
    error_log('Apply API: User authenticated - ID: ' . $userId . ', Role: ' . $user['role']);
    
    // Verify user is a fundi
    $db = getDB();
    
    // Debug: Check database connection
    if (!$db) {
        error_log('Apply API: ERROR - Database connection failed!');
        errorResponse('Database connection failed');
    }
    error_log('Apply API: Database connection successful');
    
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $userData = $stmt->fetch();
    
    if (!$userData || $userData['role'] !== 'fundi') {
        errorResponse('Access denied. Fundi account required', 403);
    }
    
    if ($method === 'POST') {
        // Get JSON input
        $input = json_decode(file_get_contents('php://input'), true);
        
        // Debug: Log the input
        error_log('Apply API: Received input: ' . json_encode($input));
        error_log('Apply API: User ID: ' . $userId);
        
        if (!$input) {
            errorResponse('Invalid input');
        }
        
        $jobId = sanitize($input['job_id'] ?? '');
        $proposedBidRaw = $input['proposed_bid'] ?? null;
        $proposedBid = $proposedBidRaw !== null ? floatval($proposedBidRaw) : null;
        $coverLetter = sanitize($input['cover_letter'] ?? '');
        
        // Debug: Log parsed values
        error_log('Apply API: Parsed values - jobId: ' . $jobId . ', proposedBidRaw: ' . var_export($proposedBidRaw, true) . ', proposedBid: ' . var_export($proposedBid, true) . ', coverLetter length: ' . strlen($coverLetter));
        
        // Validate required fields
        // Note: Don't use empty() for $proposedBid because 0 is a valid bid
        if (empty($jobId) || $proposedBid === null || $proposedBid < 0 || empty($coverLetter)) {
            error_log('Apply API: Validation failed - jobId: ' . var_export($jobId, true) . ', proposedBid: ' . var_export($proposedBid, true) . ', coverLetter length: ' . strlen($coverLetter));
            errorResponse('All fields are required');
        }
        
        // Check if job exists and is open
        $stmt = $db->prepare("SELECT * FROM jobs WHERE unique_id = ? AND status = 'open'");
        $stmt->execute([$jobId]);
        $job = $stmt->fetch();
        
        if (!$job) {
            errorResponse('Job not found or is no longer available');
        }
        
        // Check if already applied
        $stmt = $db->prepare("SELECT id FROM job_applications WHERE job_id = ? AND fundi_id = ?");
        $stmt->execute([$job['id'], $userId]);
        if ($stmt->fetch()) {
            errorResponse('You have already applied for this job');
        }
        
        // Debug: Check if table exists
        $tableCheck = $db->query("SHOW TABLES LIKE 'job_applications'");
        if ($tableCheck->rowCount() === 0) {
            error_log('Apply API: ERROR - job_applications table does not exist!');
            errorResponse('Database error: job_applications table does not exist');
        }
        error_log('Apply API: job_applications table exists');
        
        // Create application
        $uniqueId = generateUniqueId('app');
        
        error_log('Apply API: Creating application with unique_id: ' . $uniqueId);
        error_log('Apply API: Insert data - job_id: ' . $job['id'] . ', fundi_id: ' . $userId . ', proposed_bid: ' . $proposedBid);
        
        // BEGIN TRANSACTION - This is the key fix!
        error_log('Apply API: Beginning database transaction...');
        $db->beginTransaction();
        
        try {
            $stmt = $db->prepare("
                INSERT INTO job_applications (unique_id, job_id, fundi_id, proposed_bid, cover_letter, status)
                VALUES (?, ?, ?, ?, ?, 'pending')
            ");
            
            if (!$stmt) {
                error_log('Apply API: ERROR - Failed to prepare INSERT statement!');
                error_log('Apply API: PDO error: ' . json_encode($db->errorInfo()));
                throw new Exception('Failed to prepare INSERT statement');
            }
            
            $result = $stmt->execute([$uniqueId, $job['id'], $userId, $proposedBid, $coverLetter]);
            
            if (!$result) {
                error_log('Apply API: ERROR - INSERT execution failed!');
                error_log('Apply API: PDO error: ' . json_encode($stmt->errorInfo()));
                throw new Exception('INSERT execution failed');
            }
            
            $applicationId = $db->lastInsertId();
            
            error_log('Apply API: Application created with ID: ' . $applicationId);
            error_log('Apply API: INSERT successful, verifying record...');
            
            // Verify the record was inserted
            $verifyStmt = $db->prepare("SELECT * FROM job_applications WHERE id = ?");
            $verifyStmt->execute([$applicationId]);
            $verifyResult = $verifyStmt->fetch();
            
            if ($verifyResult) {
                error_log('Apply API: Record verified in database: ' . json_encode($verifyResult));
            } else {
                error_log('Apply API: WARNING - Record not found after INSERT!');
                throw new Exception('Record not found after INSERT');
            }
            
            // Update job applications count
            $stmt = $db->prepare("UPDATE jobs SET applications_count = applications_count + 1 WHERE id = ?");
            $stmt->execute([$job['id']]);
            error_log('Apply API: Updated job applications count');
            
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
                $uniqueId
            ]);
            error_log('Apply API: Created notification for client');
            
            // COMMIT TRANSACTION - This is the key fix!
            error_log('Apply API: Committing transaction...');
            $db->commit();
            error_log('Apply API: Transaction committed successfully!');
            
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
            
        } catch (Exception $e) {
            // ROLLBACK on error
            error_log('Apply API: ERROR in transaction - ' . $e->getMessage());
            error_log('Apply API: Rolling back transaction...');
            $db->rollBack();
            error_log('Apply API: Transaction rolled back');
            throw $e; // Re-throw to be caught by outer catch
        }
        
    } else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    error_log('Apply API: PDOException: ' . $e->getMessage());
    error_log('Apply API: PDOException trace: ' . $e->getTraceAsString());
    errorResponse('Database error: ' . $e->getMessage(), 500);
} catch (Exception $e) {
    error_log('Apply API: General Exception: ' . $e->getMessage());
    error_log('Apply API: Exception trace: ' . $e->getTraceAsString());
    errorResponse('Error: ' . $e->getMessage(), 500);
}
