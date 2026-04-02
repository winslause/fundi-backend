<?php
/**
 * Client Dashboard API Endpoint
 * GET /api/client/dashboard.php
 * 
 * Returns dashboard data for clients including:
 * - My posted jobs
 * - Job applications
 * - Messages
 * - Notifications
 * - Reviews
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Start session for authentication
session_start();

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
    
    // Verify user is a client
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $user = $stmt->fetch();
    
    if (!$user || $user['role'] !== 'client') {
        errorResponse('Access denied. Client account required', 403);
    }
    
    // Get all dashboard data
    $dashboardData = [
        'my_jobs' => [],
        'received_applications' => [],
        'messages' => [],
        'notifications' => [],
        'reviews_given' => [],
        'stats' => []
    ];
    
    // Get my posted jobs - use LEFT JOIN in case category doesn't exist
    $stmt = $db->prepare("
        SELECT j.*, cat.name as category_name, cat.icon as category_icon
        FROM jobs j
        LEFT JOIN categories cat ON j.category_id = cat.id
        WHERE j.client_id = ?
        ORDER BY j.posted_at DESC
    ");
    $stmt->execute([$userId]);
    $jobs = $stmt->fetchAll();
    
    // Debug: log the number of jobs found
    error_log("Dashboard: Found " . count($jobs) . " jobs for user $userId");
    
    foreach ($jobs as &$job) {
        $job['required_skills'] = jsonToArray($job['required_skills']);
        $job['attachments'] = jsonToArray($job['attachments']);
        $job['budget'] = (float)$job['budget'];
    }
    $dashboardData['my_jobs'] = $jobs;
    
    // Get applications for my jobs
    $stmt = $db->prepare("
        SELECT ja.*, j.title as job_title, j.budget as job_budget,
               u.name as fundi_name, u.profile_image as fundi_image,
               u.title as fundi_title, u.rating as fundi_rating,
               u.review_count as fundi_review_count, u.jobs_completed as fundi_jobs_completed
        FROM job_applications ja
        JOIN jobs j ON ja.job_id = j.id
        JOIN users u ON ja.fundi_id = u.id
        WHERE j.client_id = ?
        ORDER BY ja.applied_at DESC
    ");
    $stmt->execute([$userId]);
    $applications = $stmt->fetchAll();
    
    foreach ($applications as &$app) {
        $app['proposed_bid'] = (float)$app['proposed_bid'];
        $app['job_budget'] = (float)$app['job_budget'];
        $app['fundi_rating'] = (float)$app['fundi_rating'];
    }
    $dashboardData['received_applications'] = $applications;
    
    // Get messages
    $stmt = $db->prepare("
        SELECT m.*, 
               sender.name as sender_name, sender.profile_image as sender_image, sender.role as sender_role,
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
    
    // Get notifications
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
    
    // Get reviews I've given
    $stmt = $db->prepare("
        SELECT r.*, j.title as job_title,
               u.name as fundi_name, u.profile_image as fundi_image
        FROM reviews r
        JOIN jobs j ON r.job_id = j.id
        JOIN users u ON r.to_user_id = u.id
        WHERE r.from_user_id = ?
        ORDER BY r.created_at DESC
    ");
    $stmt->execute([$userId]);
    $reviews = $stmt->fetchAll();
    
    foreach ($reviews as &$review) {
        $review['rating'] = (float)$review['rating'];
        $review['images'] = jsonToArray($review['images']);
    }
    $dashboardData['reviews_given'] = $reviews;
    
    // Calculate stats
    $openJobs = count(array_filter($jobs, fn($j) => $j['status'] === 'open'));
    $activeJobs = count(array_filter($jobs, fn($j) => $j['status'] === 'in_progress'));
    $completedJobs = count(array_filter($jobs, fn($j) => $j['status'] === 'completed'));
    
    // Get client stats
    $stmt = $db->prepare("SELECT jobs_posted, total_spent FROM clients WHERE user_id = ?");
    $stmt->execute([$userId]);
    $clientStats = $stmt->fetch();
    
    $dashboardData['stats'] = [
        'jobs_posted' => (int)($clientStats['jobs_posted'] ?? count($jobs)),
        'active_jobs' => $activeJobs,
        'completed_jobs' => $completedJobs,
        'total_spent' => (float)($clientStats['total_spent'] ?? 0),
        'pending_applications' => count(array_filter($applications, fn($a) => $a['status'] === 'pending')),
        'reviews_given' => count($reviews)
    ];
    
    successResponse($dashboardData);
    
} catch (PDOException $e) {
    // Log the error
    error_log("Dashboard error: " . $e->getMessage());
    errorResponse('Failed to load dashboard: ' . $e->getMessage(), 500);
}
