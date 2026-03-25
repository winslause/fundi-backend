<?php
/**
 * Admin Jobs Management API
 * GET /api/admin/jobs.php - List all jobs
 * POST /api/admin/jobs.php - Create job
 * PUT /api/admin/jobs.php - Update job
 * DELETE /api/admin/jobs.php - Delete job
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

enableCORS();

// Send session header for Flutter Web compatibility
sendSessionHeader();

try {
    // Verify admin - support both session and token authentication
    $headers = getallheaders();
    $token = $headers['Authorization'] ?? $headers['authorization'] ?? null;
    
    $userId = null;
    
    // Try token-based authentication first
    if ($token) {
        $token = str_replace('Bearer ', '', $token);
        $tokenData = json_decode(base64_decode($token), true);
        if ($tokenData && isset($tokenData['user_id'])) {
            $userId = $tokenData['user_id'];
        }
    }
    
    // Try session-based authentication (session already started in helpers.php with correct ID)
    if (!$userId && isset($_SESSION['user_id'])) {
        $userId = $_SESSION['user_id'];
    }
    
    if (!$userId) {
        errorResponse('Authorization required', 401);
    }
    
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $user = $stmt->fetch();
    
    if (!$user || $user['role'] !== 'admin') {
        errorResponse('Access denied. Admin only', 403);
    }
    
    $method = $_SERVER['REQUEST_METHOD'];
    
    // GET - List jobs
    if ($method === 'GET') {
        $status = $_GET['status'] ?? null;
        $category = $_GET['category'] ?? null;
        $search = $_GET['search'] ?? null;
        $limit = isset($_GET['limit']) ? (int)$_GET['limit'] : 50;
        $offset = isset($_GET['offset']) ? (int)$_GET['offset'] : 0;
        
        $sql = "
            SELECT j.*, c.name as client_name, c.email as client_email,
                   cat.name as category_name
            FROM jobs j
            JOIN users c ON j.client_id = c.id
            JOIN categories cat ON j.category_id = cat.id
            WHERE 1=1
        ";
        $params = [];
        
        if ($status) {
            $sql .= " AND j.status = ?";
            $params[] = $status;
        }
        
        if ($category) {
            $sql .= " AND j.category_id = ?";
            $params[] = $category;
        }
        
        if ($search) {
            $sql .= " AND (j.title LIKE ? OR j.description LIKE ?)";
            $searchTerm = "%{$search}%";
            $params[] = $searchTerm;
            $params[] = $searchTerm;
        }
        
        $sql .= " ORDER BY j.posted_at DESC LIMIT ? OFFSET ?";
        $params[] = $limit;
        $params[] = $offset;
        
        $stmt = $db->prepare($sql);
        $stmt->execute($params);
        $jobs = $stmt->fetchAll();
        
        // Get application counts
        foreach ($jobs as &$job) {
            $stmt = $db->prepare("SELECT COUNT(*) as count FROM job_applications WHERE job_id = ?");
            $stmt->execute([$job['id']]);
            $job['applications_count_db'] = (int)$stmt->fetch()['count'];
            $job['budget'] = (float)$job['budget'];
        }
        
        successResponse(['jobs' => $jobs, 'count' => count($jobs)]);
    }
    
    // PUT - Update job status or featured status
    elseif ($method === 'PUT') {
        $data = getJsonInput();
        validateRequired($data, ['job_id']);
        
        $jobId = (int)$data['job_id'];
        $updates = [];
        $params = [];
        
        // Support both status and is_featured updates
        $allowedFields = ['status', 'is_featured'];
        
        foreach ($allowedFields as $field) {
            if (isset($data[$field])) {
                $updates[] = "$field = ?";
                $params[] = $data[$field];
            }
        }
        
        if (empty($updates)) {
            errorResponse('No fields to update');
        }
        
        if (isset($data['status'])) {
            $status = sanitize($data['status']);
            if (!in_array($status, ['open', 'in_progress', 'completed', 'cancelled'])) {
                errorResponse('Invalid status');
            }
        }
        
        $params[] = $jobId;
        
        $sql = "UPDATE jobs SET " . implode(', ', $updates) . " WHERE id = ?";
        $stmt = $db->prepare($sql);
        $stmt->execute($params);
        
        // Notify assigned fundi if status changed
        if (in_array($status, ['completed', 'cancelled'])) {
            $stmt = $db->prepare("SELECT assigned_fundi_id FROM jobs WHERE id = ?");
            $stmt->execute([$jobId]);
            $job = $stmt->fetch();
            
            if ($job && $job['assigned_fundi_id']) {
                // Create notification
                $notifId = generateUniqueId('notif');
                $title = $status === 'completed' ? 'Job Completed' : 'Job Cancelled';
                $body = "Your job has been marked as {$status}";
                
                $stmt = $db->prepare("
                    INSERT INTO notifications (unique_id, user_id, title, body, action_id, action_type)
                    VALUES (?, ?, ?, ?, ?, ?)
                ");
                $stmt->execute([$notifId, $job['assigned_fundi_id'], $title, $body, $jobId, 'job']);
            }
        }
        
        successResponse(null, 'Job updated successfully');
    }
    
    // DELETE - Delete job
    elseif ($method === 'DELETE') {
        $data = getJsonInput();
        validateRequired($data, ['job_id']);
        
        $jobId = (int)$data['job_id'];
        
        $stmt = $db->prepare("DELETE FROM jobs WHERE id = ?");
        $stmt->execute([$jobId]);
        
        successResponse(null, 'Job deleted successfully');
    }
    
    else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Error: ' . $e->getMessage(), 500);
}
