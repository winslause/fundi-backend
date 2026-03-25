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
    
    // Get contact messages (from notifications with action_type = 'contact')
    $stmt = $db->query("
        SELECT id, user_id, title, body, action_type, is_read, created_at
        FROM notifications
        WHERE action_type = 'contact'
        ORDER BY created_at DESC
        LIMIT 50
    ");
    $contactMessages = $stmt->fetchAll();
    
    // Get recent activities (combine recent users and jobs)
    $activities = [];
    
    // Recent user registrations
    $stmt = $db->query("
        SELECT 'user_registered' as type, id, name, role, created_at
        FROM users
        ORDER BY created_at DESC
        LIMIT 5
    ");
    $recentRegistrations = $stmt->fetchAll();
    
    // Recent jobs posted
    $stmt = $db->query("
        SELECT 'job_posted' as type, id, unique_id, title, status, posted_at
        FROM jobs
        ORDER BY posted_at DESC
        LIMIT 5
    ");
    $recentJobsPosted = $stmt->fetchAll();
    
    // Combine and sort activities by timestamp
    $allActivities = [];
    foreach ($recentRegistrations as $r) {
        $allActivities[] = [
            'type' => 'user_registered',
            'id' => $r['id'],
            'title' => 'New ' . $r['role'] . ' registered',
            'description' => $r['name'] . ' just joined as a ' . ucfirst($r['role']),
            'timestamp' => $r['created_at'],
            'icon' => 'person_add'
        ];
    }
    foreach ($recentJobsPosted as $j) {
        $allActivities[] = [
            'type' => 'job_posted',
            'id' => $j['id'],
            'title' => 'New job posted',
            'description' => $j['title'] . ' job posted in ' . $j['status'],
            'timestamp' => $j['posted_at'],
            'icon' => 'work'
        ];
    }
    
    // Sort by timestamp descending
    usort($allActivities, function($a, $b) {
        return strtotime($b['timestamp']) - strtotime($a['timestamp']);
    });
    
    // Take top 10 activities
    $recentActivities = array_slice($allActivities, 0, 10);
    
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
        'categories' => $categories,
        'contact_messages' => $contactMessages,
        'recent_activities' => $recentActivities
    ];
    
    successResponse($dashboardData);
    
} catch (PDOException $e) {
    errorResponse('Error: ' . $e->getMessage(), 500);
}
