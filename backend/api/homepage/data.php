<?php
/**
 * Homepage API
 * Fetches featured fundis and jobs for the homepage
 */

// CORS fix - MUST be at the very top before any output
require_once dirname(__DIR__) . '/cors_handler.php';

// Disable HTML error display
ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);

require_once dirname(__DIR__, 2) . '/config/database.php';

$method = $_SERVER['REQUEST_METHOD'];

if ($method !== 'GET') {
    echo json_encode([
        'success' => false,
        'message' => 'Invalid request method'
    ]);
    exit;
}

try {
    $db = Database::getInstance()->getConnection();
    
    // Get featured fundis - highest rated verified fundis, or latest registered if no fundi has more than 1 star
    // First try to get fundis with rating > 1
    $fundiStmt = $db->prepare("
        SELECT 
            u.id,
            u.unique_id,
            u.name,
            u.email,
            u.phone,
            u.profile_image,
            u.location,
            u.title,
            u.bio,
            u.hourly_rate,
            u.is_available,
            u.is_verified,
            u.is_featured,
            u.rating,
            u.review_count,
            u.jobs_completed,
            u.created_at,
            GROUP_CONCAT(DISTINCT fs.skill SEPARATOR ', ') as skills
        FROM users u
        LEFT JOIN fundi_skills fs ON u.id = fs.fundi_id
        WHERE u.role = 'fundi' AND u.is_verified = 1 AND u.rating > 1
        GROUP BY u.id
        ORDER BY u.rating DESC, u.review_count DESC
        LIMIT 10
    ");
    $fundiStmt->execute();
    $featuredFundis = $fundiStmt->fetchAll(PDO::FETCH_ASSOC);
    
    // If no fundis with rating > 1, get the latest registered verified fundis
    if (empty($featuredFundis)) {
        $fundiStmt = $db->prepare("
            SELECT 
                u.id,
                u.unique_id,
                u.name,
                u.email,
                u.phone,
                u.profile_image,
                u.location,
                u.title,
                u.bio,
                u.hourly_rate,
                u.is_available,
                u.is_verified,
                u.is_featured,
                u.rating,
                u.review_count,
                u.jobs_completed,
                u.created_at,
                GROUP_CONCAT(DISTINCT fs.skill SEPARATOR ', ') as skills
            FROM users u
            LEFT JOIN fundi_skills fs ON u.id = fs.fundi_id
            WHERE u.role = 'fundi' AND u.is_verified = 1
            GROUP BY u.id
            ORDER BY u.created_at DESC
            LIMIT 10
        ");
        $fundiStmt->execute();
        $featuredFundis = $fundiStmt->fetchAll(PDO::FETCH_ASSOC);
    }
    
    // Get featured jobs - latest posted jobs
    $jobStmt = $db->prepare("
        SELECT 
            j.id,
            j.unique_id,
            j.title,
            j.description,
            j.budget,
            j.location,
            j.required_skills,
            j.status,
            j.is_featured,
            j.applications_count,
            j.posted_at,
            j.deadline,
            c.name as category_name,
            c.icon as category_icon,
            u.name as client_name,
            u.profile_image as client_image
        FROM jobs j
        JOIN categories c ON j.category_id = c.id
        JOIN users u ON j.client_id = u.id
        WHERE j.status = 'open'
        ORDER BY j.posted_at DESC
        LIMIT 10
    ");
    $jobStmt->execute();
    $featuredJobs = $jobStmt->fetchAll(PDO::FETCH_ASSOC);
    
    // Get all categories
    $catStmt = $db->query("
        SELECT id, unique_id, name, icon, color
        FROM categories
        WHERE is_active = 1
        ORDER BY name
    ");
    $categories = $catStmt->fetchAll(PDO::FETCH_ASSOC);
    
    // Get stats
    $statsStmt = $db->query("
        SELECT 
            (SELECT COUNT(*) FROM users WHERE role = 'fundi') as total_fundis,
            (SELECT COUNT(*) FROM users WHERE role = 'client') as total_clients,
            (SELECT COUNT(*) FROM jobs WHERE status = 'open') as open_jobs,
            (SELECT COUNT(*) FROM jobs) as total_jobs
    ");
    $stats = $statsStmt->fetch(PDO::FETCH_ASSOC);
    
    echo json_encode([
        'success' => true,
        'message' => 'Homepage data fetched successfully',
        'data' => [
            'featured_fundis' => $featuredFundis,
            'featured_jobs' => $featuredJobs,
            'categories' => $categories,
            'stats' => $stats
        ]
    ]);
    
} catch (Exception $e) {
    error_log('Homepage API Error: ' . $e->getMessage());
    echo json_encode([
        'success' => false,
        'message' => 'Error fetching homepage data'
    ]);
}
