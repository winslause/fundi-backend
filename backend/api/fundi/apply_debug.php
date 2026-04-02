<?php
/**
 * Enhanced Apply Endpoint with Detailed Logging
 * This version includes comprehensive debugging for troubleshooting
 */

// Enable error reporting for debugging
error_reporting(E_ALL);
ini_set('display_errors', 0);
ini_set('log_errors', 1);

// Start output buffering to prevent any accidental output
ob_start();

// Log function for consistent formatting
function debugLog($message, $data = null) {
    $timestamp = date('Y-m-d H:i:s');
    $logMessage = "Apply API [{$timestamp}]: {$message}";
    if ($data !== null) {
        $logMessage .= " - " . json_encode($data);
    }
    error_log($logMessage);
}

debugLog("=== NEW REQUEST STARTED ===");
debugLog("Request Method", $_SERVER['REQUEST_METHOD']);
debugLog("Request URI", $_SERVER['REQUEST_URI'] ?? 'N/A');
debugLog("Remote Addr", $_SERVER['REMOTE_ADDR'] ?? 'N/A');

// Include required files
require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Handle preflight requests
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    debugLog("Handling OPTIONS preflight request");
    http_response_code(200);
    exit;
}

// Start session
debugLog("Starting session");
startSession();

// Check if user is logged in
debugLog("Checking authentication");
if (!isLoggedIn()) {
    debugLog("ERROR: User not authenticated");
    debugLog("Session data", $_SESSION);
    debugLog("Session ID", session_id());
    errorResponse('Authentication required', 401);
}

$user = getCurrentUser();
debugLog("User authenticated", $user);

// Verify user is a fundi
if ($user['role'] !== 'fundi') {
    debugLog("ERROR: User is not a fundi", ['role' => $user['role']]);
    errorResponse('Only fundis can apply for jobs', 403);
}

// Get database connection
debugLog("Getting database connection");
$db = getDB();

if (!$db) {
    debugLog("ERROR: Database connection failed");
    errorResponse('Database connection failed', 500);
}
debugLog("Database connection successful");

// Check request method
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    debugLog("ERROR: Invalid request method", ['method' => $_SERVER['REQUEST_METHOD']]);
    errorResponse('Method not allowed', 405);
}

// Get JSON input
debugLog("Reading JSON input");
$input = json_decode(file_get_contents('php://input'), true);

if (json_last_error() !== JSON_ERROR_NONE) {
    debugLog("ERROR: Invalid JSON input", ['error' => json_last_error_msg()]);
    errorResponse('Invalid JSON input', 400);
}

debugLog("Received input data", $input);

// Validate required fields
// Note: Don't use empty() for $proposedBid because 0 is a valid bid
$jobId = intval($input['job_id'] ?? 0);
$proposedBid = floatval($input['proposed_bid'] ?? 0);
$coverLetter = trim($input['cover_letter'] ?? '');

if ($jobId <= 0 || $proposedBid < 0 || empty($coverLetter)) {
    debugLog("ERROR: Validation failed", ['job_id' => $jobId, 'proposed_bid' => $proposedBid, 'cover_letter_length' => strlen($coverLetter)]);
    errorResponse('All fields are required');
}

$jobId = intval($input['job_id']);
$proposedBid = floatval($input['proposed_bid']);
$coverLetter = trim($input['cover_letter']);

debugLog("Parsed input", [
    'job_id' => $jobId,
    'proposed_bid' => $proposedBid,
    'cover_letter_length' => strlen($coverLetter)
]);

// Validate job exists and is open
debugLog("Checking if job exists and is open", ['job_id' => $jobId]);
$stmt = $db->prepare("SELECT id, status, title FROM jobs WHERE id = ?");
$stmt->execute([$jobId]);
$job = $stmt->fetch(PDO::FETCH_ASSOC);

if (!$job) {
    debugLog("ERROR: Job not found", ['job_id' => $jobId]);
    errorResponse('Job not found', 404);
}

debugLog("Job found", $job);

if ($job['status'] !== 'open') {
    debugLog("ERROR: Job is not open", ['status' => $job['status']]);
    errorResponse('Job is not open for applications', 400);
}

// Check if already applied
debugLog("Checking for duplicate application");
$stmt = $db->prepare("SELECT id FROM job_applications WHERE job_id = ? AND fundi_id = ?");
$stmt->execute([$jobId, $user['id']]);
$existing = $stmt->fetch(PDO::FETCH_ASSOC);

if ($existing) {
    debugLog("ERROR: Already applied", ['existing_id' => $existing['id']]);
    errorResponse('You have already applied for this job', 400);
}

// Generate unique ID
$uniqueId = 'app_' . uniqid();
debugLog("Generated unique ID", ['unique_id' => $uniqueId]);

// Begin transaction
debugLog("Beginning database transaction");
$db->beginTransaction();

try {
    // Insert application
    debugLog("Inserting application");
    $stmt = $db->prepare("
        INSERT INTO job_applications (unique_id, job_id, fundi_id, proposed_bid, cover_letter, status, created_at)
        VALUES (?, ?, ?, ?, ?, 'pending', NOW())
    ");
    
    $result = $stmt->execute([
        $uniqueId,
        $jobId,
        $user['id'],
        $proposedBid,
        $coverLetter
    ]);
    
    if (!$result) {
        debugLog("ERROR: Insert failed", $stmt->errorInfo());
        throw new Exception('Failed to insert application');
    }
    
    $applicationId = $db->lastInsertId();
    debugLog("Application inserted successfully", ['id' => $applicationId]);
    
    // Update job applications count
    debugLog("Updating job applications count");
    $stmt = $db->prepare("UPDATE jobs SET applications_count = applications_count + 1 WHERE id = ?");
    $result = $stmt->execute([$jobId]);
    
    if (!$result) {
        debugLog("ERROR: Failed to update applications count", $stmt->errorInfo());
        throw new Exception('Failed to update applications count');
    }
    
    debugLog("Applications count updated");
    
    // Commit transaction
    debugLog("Committing transaction");
    $db->commit();
    debugLog("Transaction committed successfully");
    
    // Clear output buffer and send response
    ob_end_clean();
    
    debugLog("Sending success response");
    successResponse([
        'application_id' => $applicationId,
        'unique_id' => $uniqueId,
        'message' => 'Application submitted successfully'
    ]);
    
} catch (Exception $e) {
    // Rollback transaction on error
    debugLog("ERROR: Exception occurred, rolling back transaction", [
        'message' => $e->getMessage(),
        'trace' => $e->getTraceAsString()
    ]);
    
    $db->rollBack();
    debugLog("Transaction rolled back");
    
    ob_end_clean();
    errorResponse('Failed to submit application: ' . $e->getMessage(), 500);
}

debugLog("=== REQUEST COMPLETED ===");
