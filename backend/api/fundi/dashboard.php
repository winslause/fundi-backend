<?php
/**
 * Fundi Dashboard API Endpoint
 * GET /api/fundi/dashboard.php
 * 
 * Returns dashboard data for fundis including:
 * - Available jobs
 * - My applications
 * - My assigned jobs
 * - Messages
 * - Notifications
 * - Reviews received
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();
sendSessionHeader();

// Only allow GET requests
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    errorResponse('Method not allowed', 405);
}

try {
    // Check if user is logged in via session
    if (!isset($_SESSION['user_id'])) {
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $userId = $_SESSION['user_id'];
    
    // Verify user is a fundi
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $user = $stmt->fetch();
    
    if (!$user || $user['role'] !== 'fundi') {
        errorResponse('Access denied. Fundi account required', 403);
    }
    
    // Get all dashboard data
    $dashboardData = [
        'available_jobs' => [],
        'my_applications' => [],
        'my_jobs' => [],
        'messages' => [],
        'notifications' => [],
        'reviews' => [],
        'stats' => []
    ];
    
    // Get available jobs (open jobs)
    $stmt = $db->prepare("
        SELECT j.*, c.name as client_name, c.profile_image as client_image,
               c.rating as client_rating, c.review_count as client_review_count,
               cat.name as category_name, cat.icon as category_icon
        FROM jobs j
        JOIN users c ON j.client_id = c.id
        JOIN categories cat ON j.category_id = cat.id
        WHERE j.status = 'open'
        ORDER BY j.is_featured DESC, j.posted_at DESC
        LIMIT 50
    ");
    $stmt->execute();
    $jobs = $stmt->fetchAll();
    
    foreach ($jobs as &$job) {
        $job['required_skills'] = jsonToArray($job['required_skills']);
        $job['attachments'] = jsonToArray($job['attachments']);
        $job['is_featured'] = (bool)$job['is_featured'];
        $job['budget'] = (float)$job['budget'];
        $job['client_rating'] = (float)($job['client_rating'] ?? 0);
        $job['client_review_count'] = (int)($job['client_review_count'] ?? 0);
    }
    $dashboardData['available_jobs'] = $jobs;
    
    // Get my applications
    $stmt = $db->prepare("
        SELECT ja.*, j.title as job_title, j.budget as job_budget, 
               j.location as job_location, j.status as job_status,
               j.unique_id as job_unique_id
        FROM job_applications ja
        JOIN jobs j ON ja.job_id = j.id
        WHERE ja.fundi_id = ?
        ORDER BY ja.applied_at DESC
    ");
    $stmt->execute([$userId]);
    $applications = $stmt->fetchAll();
    
    foreach ($applications as &$app) {
        $app['proposed_bid'] = (float)$app['proposed_bid'];
        $app['job_budget'] = (float)$app['job_budget'];
    }
    $dashboardData['my_applications'] = $applications;
    
    // Get my assigned jobs (jobs where I'm the assigned fundi)
    $stmt = $db->prepare("
        SELECT j.*, c.name as client_name, c.profile_image as client_image,
               c.rating as client_rating, c.review_count as client_review_count,
               cat.name as category_name
        FROM jobs j
        JOIN users c ON j.client_id = c.id
        JOIN categories cat ON j.category_id = cat.id
        WHERE j.assigned_fundi_id = ?
        ORDER BY 
            CASE j.status 
                WHEN 'in_progress' THEN 1 
                WHEN 'open' THEN 2 
                WHEN 'completed' THEN 3 
                ELSE 4 
            END,
            j.posted_at DESC
    ");
    $stmt->execute([$userId]);
    $myJobs = $stmt->fetchAll();
    
    foreach ($myJobs as &$job) {
        $job['required_skills'] = jsonToArray($job['required_skills']);
        $job['attachments'] = jsonToArray($job['attachments']);
        $job['budget'] = (float)$job['budget'];
        $job['client_rating'] = (float)($job['client_rating'] ?? 0);
        $job['client_review_count'] = (int)($job['client_review_count'] ?? 0);
    }
    $dashboardData['my_jobs'] = $myJobs;
    
    // Get messages
    $stmt = $db->prepare("
        SELECT m.*, 
               sender.name as sender_name, sender.profile_image as sender_image,
               receiver.name as receiver_name, receiver.profile_image as receiver_image, receiver.role as receiver_role,
               CASE 
                   WHEN m.sender_id = ? THEN receiver.name
                   ELSE sender.name
               END as other_user_name,
               CASE 
                   WHEN m.sender_id = ? THEN receiver.profile_image
                   ELSE sender.profile_image
               END as other_user_image,
               CASE 
                   WHEN m.sender_id = ? THEN receiver.role
                   ELSE sender.role
               END as other_user_role
        FROM messages m
        JOIN users sender ON m.sender_id = sender.id
        JOIN users receiver ON m.receiver_id = receiver.id
        WHERE m.sender_id = ? OR m.receiver_id = ?
        ORDER BY m.created_at DESC
        LIMIT 50
    ");
    $stmt->execute([$userId, $userId, $userId, $userId, $userId]);
    $messages = $stmt->fetchAll();
    $dashboardData['messages'] = $messages;
    
    // Get notifications for this fundi
    $stmt = $db->prepare("
        SELECT * FROM notifications 
        WHERE user_id = ?
        ORDER BY created_at DESC
        LIMIT 30
    ");
    $stmt->execute([$userId]);
    $notifications = $stmt->fetchAll();
    
    foreach ($notifications as &$notif) {
        $notif['is_read'] = (bool)$notif['is_read'];
    }
    $dashboardData['notifications'] = $notifications;
    
    // Get reviews received
    $stmt = $db->prepare("
        SELECT r.*, j.title as job_title,
               u.name as reviewer_name, u.profile_image as reviewer_image
        FROM reviews r
        JOIN jobs j ON r.job_id = j.id
        JOIN users u ON r.from_user_id = u.id
        WHERE r.to_user_id = ?
        ORDER BY r.created_at DESC
    ");
    $stmt->execute([$userId]);
    $reviews = $stmt->fetchAll();
    
    foreach ($reviews as &$review) {
        $review['rating'] = (float)$review['rating'];
        $review['images'] = jsonToArray($review['images']);
    }
    $dashboardData['reviews'] = $reviews;
    
    // Calculate stats
    $pendingApplications = count(array_filter($applications, fn($a) => $a['status'] === 'pending'));
    $activeJobs = count(array_filter($myJobs, fn($j) => $j['status'] === 'in_progress'));
    $completedJobs = count(array_filter($myJobs, fn($j) => $j['status'] === 'completed'));
    
    // Get user earnings and rating
    $stmt = $db->prepare("SELECT earnings, rating, review_count, jobs_completed FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $fundiStats = $stmt->fetch();
    
    $dashboardData['stats'] = [
        'available_jobs_count' => count($jobs),
        'pending_applications' => $pendingApplications,
        'active_jobs' => $activeJobs,
        'completed_jobs' => $completedJobs,
        'total_earnings' => (float)$fundiStats['earnings'],
        'rating' => (float)$fundiStats['rating'],
        'review_count' => (int)$fundiStats['review_count'],
        'jobs_completed' => (int)$fundiStats['jobs_completed']
    ];
    
    successResponse($dashboardData);
    
} catch (PDOException $e) {
    errorResponse('Failed to load dashboard: ' . $e->getMessage(), 500);
}
