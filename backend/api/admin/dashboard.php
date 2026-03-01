<?php
/**
 * Admin Dashboard API Endpoint
 * GET /api/admin/dashboard.php
 * 
 * Returns admin dashboard data including:
 * - All users (clients, fundis, admins)
 * - All jobs
 * - All categories
 * - Platform statistics
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Start session for authentication
session_start();

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    errorResponse('Method not allowed', 405);
}

try {
    // Check if user is logged in via session
    if (!isset($_SESSION['user_id'])) {
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $userId = $_SESSION['user_id'];
    
    // Verify user is admin
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $user = $stmt->fetch();
    
    if (!$user || $user['role'] !== 'admin') {
        errorResponse('Access denied. Admin account required', 403);
    }
    
    $dashboardData = [];
    
    // Get total users by role
    $stmt = $db->query("
        SELECT role, COUNT(*) as count 
        FROM users 
        GROUP BY role
    ");
    $roleCounts = $stmt->fetchAll();
    $totalClients = 0;
    $totalFundis = 0;
    foreach ($roleCounts as $rc) {
        if ($rc['role'] === 'client') $totalClients = (int)$rc['count'];
        if ($rc['role'] === 'fundi') $totalFundis = (int)$rc['count'];
    }
    
    // Get job stats
    $stmt = $db->query("
        SELECT status, COUNT(*) as count 
        FROM jobs 
        GROUP BY status
    ");
    $jobStatusCounts = $stmt->fetchAll();
    $openJobs = 0;
    $activeJobs = 0;
    $completedJobs = 0;
    foreach ($jobStatusCounts as $js) {
        if ($js['status'] === 'open') $openJobs = (int)$js['count'];
        if ($js['status'] === 'in_progress') $activeJobs = (int)$js['count'];
        if ($js['status'] === 'completed') $completedJobs = (int)$js['count'];
    }
    
    // Get total jobs and applications
    $stmt = $db->query("SELECT COUNT(*) as total FROM jobs");
    $totalJobs = (int)$stmt->fetch()['total'];
    
    $stmt = $db->query("SELECT COUNT(*) as total FROM job_applications");
    $totalApplications = (int)$stmt->fetch()['total'];
    
    // Get recent registrations
    $stmt = $db->query("
        SELECT id, name, email, role, created_at 
        FROM users 
        ORDER BY created_at DESC 
        LIMIT 10
    ");
    $recentUsers = $stmt->fetchAll();
    
    // Get recent jobs
    $stmt = $db->query("
        SELECT j.id, j.unique_id, j.title, j.status, j.budget, j.posted_at,
               c.name as client_name
        FROM jobs j
        JOIN users c ON j.client_id = c.id
        ORDER BY j.posted_at DESC 
        LIMIT 10
    ");
    $recentJobs = $stmt->fetchAll();
    
    // Get top rated fundis
    $stmt = $db->query("
        SELECT id, unique_id, name, email, rating, review_count, jobs_completed
        FROM users 
        WHERE role = 'fundi' 
        ORDER BY rating DESC 
        LIMIT 10
    ");
    $topFundis = $stmt->fetchAll();
    
    // Get all categories with counts
    $stmt = $db->query("
        SELECT c.*, 
               (SELECT COUNT(*) FROM jobs WHERE category_id = c.id) as job_count,
               (SELECT COUNT(DISTINCT u.id) FROM users u 
                JOIN fundi_skills fs ON u.id = fs.fundi_id 
                WHERE fs.skill LIKE CONCAT('%', c.name, '%')) as fundi_count
        FROM categories c
        WHERE c.is_active = 1
    ");
    $categories = $stmt->fetchAll();
    
    $dashboardData = [
        'stats' => [
            'total_users' => $totalClients + $totalFundis + 1,
            'total_clients' => $totalClients,
            'total_fundis' => $totalFundis,
            'total_jobs' => $totalJobs,
            'open_jobs' => $openJobs,
            'active_jobs' => $activeJobs,
            'completed_jobs' => $completedJobs,
            'total_applications' => $totalApplications
        ],
        'recent_users' => $recentUsers,
        'recent_jobs' => $recentJobs,
        'top_fundis' => $topFundis,
        'categories' => $categories
    ];
    
    successResponse($dashboardData);
    
} catch (PDOException $e) {
    errorResponse('Error: ' . $e->getMessage(), 500);
}
