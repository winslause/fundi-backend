<?php
/**
 * Get All Jobs API Endpoint
 * GET /api/jobs/all.php
 * 
 * Returns all open jobs with optional filters - public endpoint
 */

// CORS fix - MUST be at the very top before any output
require_once dirname(__DIR__) . '/cors_handler.php';

// Handle OPTIONS preflight - exit early before any other checks
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    // CORS headers are already set by cors_handler.php
    http_response_code(200);
    exit;
}

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Only allow GET requests
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    errorResponse('Method not allowed', 405);
}

try {
    $db = getDB();
    
    // Get query parameters for filtering
    $category = $_GET['category'] ?? null;
    $search = $_GET['search'] ?? null;
    $minBudget = isset($_GET['min_budget']) ? (float)$_GET['min_budget'] : null;
    $maxBudget = isset($_GET['max_budget']) ? (float)$_GET['max_budget'] : null;
    $limit = isset($_GET['limit']) ? (int)$_GET['limit'] : 50;
    $offset = isset($_GET['offset']) ? (int)$_GET['offset'] : 0;
    
    // Build query
    $sql = "
        SELECT 
            j.id,
            j.unique_id,
            j.title,
            j.description,
            j.budget,
            j.location,
            j.required_skills,
            j.attachments,
            j.status,
            j.is_featured,
            j.applications_count,
            j.posted_at,
            j.deadline,
            j.client_id,
            c.id as category_id,
            c.name as category_name,
            c.icon as category_icon,
            c.color as category_color,
            u.name as client_name,
            u.profile_image as client_image,
            u.rating as client_rating,
            u.review_count as client_review_count
        FROM jobs j
        JOIN categories c ON j.category_id = c.id
        JOIN users u ON j.client_id = u.id
        WHERE j.status = 'open'
    ";
    
    $params = [];
    
    // Category filter
    if ($category) {
        $sql .= " AND c.id = ?";
        $params[] = $category;
    }
    
    // Search filter
    if ($search) {
        $sql .= " AND (j.title LIKE ? OR j.description LIKE ? OR j.location LIKE ?)";
        $searchTerm = "%{$search}%";
        $params[] = $searchTerm;
        $params[] = $searchTerm;
        $params[] = $searchTerm;
    }
    
    // Budget range filter
    if ($minBudget !== null) {
        $sql .= " AND j.budget >= ?";
        $params[] = $minBudget;
    }
    
    if ($maxBudget !== null) {
        $sql .= " AND j.budget <= ?";
        $params[] = $maxBudget;
    }
    
    // Order by featured first, then by posted date
    $sql .= " ORDER BY j.is_featured DESC, j.posted_at DESC LIMIT ? OFFSET ?";
    $params[] = $limit;
    $params[] = $offset;
    
    $stmt = $db->prepare($sql);
    $stmt->execute($params);
    $jobs = $stmt->fetchAll();
    
    // Format jobs data
    foreach ($jobs as &$job) {
        $job['required_skills'] = $job['required_skills'] ? jsonToArray($job['required_skills']) : [];
        $job['attachments'] = $job['attachments'] ? jsonToArray($job['attachments']) : [];
        $job['budget'] = (float)$job['budget'];
        $job['is_featured'] = (bool)$job['is_featured'];
        $job['applications_count'] = (int)$job['applications_count'];
        $job['client_rating'] = (float)$job['client_rating'];
        $job['client_review_count'] = (int)$job['client_review_count'];
    }
    
    // Get total count for pagination
    $countSql = "
        SELECT COUNT(*) as total
        FROM jobs j
        JOIN categories c ON j.category_id = c.id
        WHERE j.status = 'open'
    ";
    
    $countParams = [];
    if ($category) {
        $countSql .= " AND c.id = ?";
        $countParams[] = $category;
    }
    if ($search) {
        $countSql .= " AND (j.title LIKE ? OR j.description LIKE ? OR j.location LIKE ?)";
        $searchTerm = "%{$search}%";
        $countParams[] = $searchTerm;
        $countParams[] = $searchTerm;
        $countParams[] = $searchTerm;
    }
    if ($minBudget !== null) {
        $countSql .= " AND j.budget >= ?";
        $countParams[] = $minBudget;
    }
    if ($maxBudget !== null) {
        $countSql .= " AND j.budget <= ?";
        $countParams[] = $maxBudget;
    }
    
    $countStmt = $db->prepare($countSql);
    $countStmt->execute($countParams);
    $countResult = $countStmt->fetch();
    $total = $countResult['total'];
    
    successResponse([
        'jobs' => $jobs,
        'total' => $total,
        'limit' => $limit,
        'offset' => $offset
    ]);
    
} catch (PDOException $e) {
    errorResponse('Failed to fetch jobs: ' . $e->getMessage(), 500);
}
