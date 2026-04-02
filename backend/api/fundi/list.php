<?php
/**
 * Get Fundis List API Endpoint
 * GET /api/fundi/list.php
 * 
 * Returns list of fundis with optional filters
 */

// CORS fix - MUST be at the very top before any output
require_once dirname(__DIR__) . '/cors_handler.php';
require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Only allow GET requests
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    errorResponse('Method not allowed', 405);
}

try {
    $db = getDB();
    
    // Get query parameters
    $category = $_GET['category'] ?? null;
    $search = $_GET['search'] ?? null;
    $featured = isset($_GET['featured']) ? $_GET['featured'] === 'true' : null;
    $available = isset($_GET['available']) ? $_GET['available'] === 'true' : null;
    $limit = isset($_GET['limit']) ? (int)$_GET['limit'] : 20;
    $offset = isset($_GET['offset']) ? (int)$_GET['offset'] : 0;
    
    // Build query
    $sql = "
        SELECT u.*, 
               GROUP_CONCAT(DISTINCT fs.skill) as skills,
               GROUP_CONCAT(DISTINCT fc.certification) as certifications
        FROM users u
        LEFT JOIN fundi_skills fs ON u.id = fs.fundi_id
        LEFT JOIN fundi_certifications fc ON u.id = fc.fundi_id
        WHERE u.role = 'fundi'
    ";
    
    $params = [];
    
    if ($featured !== null) {
        $sql .= " AND u.is_featured = ?";
        $params[] = $featured ? 1 : 0;
    }
    
    if ($available !== null) {
        $sql .= " AND u.is_available = ?";
        $params[] = $available ? 1 : 0;
    }
    
    if ($search) {
        $sql .= " AND (u.name LIKE ? OR u.title LIKE ? OR u.bio LIKE ?)";
        $searchTerm = "%{$search}%";
        $params[] = $searchTerm;
        $params[] = $searchTerm;
        $params[] = $searchTerm;
    }
    
    $sql .= " GROUP BY u.id ORDER BY u.is_featured DESC, u.rating DESC LIMIT ? OFFSET ?";
    $params[] = $limit;
    $params[] = $offset;
    
    $stmt = $db->prepare($sql);
    $stmt->execute($params);
    $fundis = $stmt->fetchAll();
    
    // Format fundis data
    foreach ($fundis as &$fundi) {
        $fundi['skills'] = $fundi['skills'] ? explode(',', $fundi['skills']) : [];
        $fundi['certifications'] = $fundi['certifications'] ? explode(',', $fundi['certifications']) : [];
        $fundi['hourly_rate'] = (float)$fundi['hourly_rate'];
        $fundi['rating'] = (float)$fundi['rating'];
        $fundi['earnings'] = (float)$fundi['earnings'];
        $fundi['is_available'] = (bool)$fundi['is_available'];
        $fundi['is_verified'] = (bool)$fundi['is_verified'];
        $fundi['is_featured'] = (bool)$fundi['is_featured'];
        unset($fundi['password']);
    }
    
    successResponse([
        'fundis' => $fundis,
        'count' => count($fundis),
        'limit' => $limit,
        'offset' => $offset
    ]);
    
} catch (PDOException $e) {
    errorResponse('Failed to fetch fundis: ' . $e->getMessage(), 500);
}
