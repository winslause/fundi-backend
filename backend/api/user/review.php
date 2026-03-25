<?php
/**
 * User Reviews API Endpoint
 * POST /api/user/review.php
 * 
 * Submit and manage reviews for completed jobs
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Start session for authentication
session_start();

// Check authentication
if (!isset($_SESSION['user_id'])) {
    errorResponse('Authentication required', 401);
}

$userId = $_SESSION['user_id'];

// Handle different actions
$method = $_SERVER['REQUEST_METHOD'];

if ($method === 'POST') {
    // Submit a new review
    $data = json_decode(file_get_contents('php://input'), true);
    
    if (!isset($data['job_id']) || !isset($data['to_user_id']) || !isset($data['rating'])) {
        errorResponse('Missing required fields: job_id, to_user_id, rating', 400);
    }
    
    $jobId = sanitize($data['job_id']);
    $toUserId = sanitize($data['to_user_id']);
    $rating = (float)$data['rating'];
    $comment = isset($data['comment']) ? sanitize($data['comment']) : null;
    
    // Validate rating
    if ($rating < 1 || $rating > 5) {
        errorResponse('Rating must be between 1 and 5', 400);
    }
    
    // Don't allow self-review
    if ($userId === $toUserId) {
        errorResponse('Cannot review yourself', 400);
    }
    
    try {
        $db = getDB();
        
        // Verify job exists and is completed
        $jobCheck = $db->prepare("
            SELECT id, status, client_id, assigned_fundi_id 
            FROM jobs 
            WHERE id = ? AND status = 'completed'
        ");
        $jobCheck->execute([$jobId]);
        $job = $jobCheck->fetch();
        
        if (!$job) {
            errorResponse('Job not found or not completed', 404);
        }
        
        // Verify user is either client or fundi of the job
        if ($job['client_id'] !== $userId && $job['assigned_fundi_id'] !== $userId) {
            errorResponse('Not authorized to review this job', 403);
        }
        
        // Verify the to_user_id is the other party
        if ($userId === $job['client_id'] && $toUserId !== $job['assigned_fundi_id']) {
            errorResponse('Invalid review recipient', 400);
        }
        if ($userId === $job['assigned_fundi_id'] && $toUserId !== $job['client_id']) {
            errorResponse('Invalid review recipient', 400);
        }
        
        // Check if review already exists
        $existingReview = $db->prepare("
            SELECT id FROM reviews 
            WHERE job_id = ? AND from_user_id = ?
        ");
        $existingReview->execute([$jobId, $userId]);
        if ($existingReview->fetch()) {
            errorResponse('You have already reviewed this job', 400);
        }
        
        // Insert review
        $insertReview = $db->prepare("
            INSERT INTO reviews (job_id, from_user_id, to_user_id, rating, comment, created_at)
            VALUES (?, ?, ?, ?, ?, NOW())
        ");
        $insertReview->execute([$jobId, $userId, $toUserId, $rating, $comment]);
        
        // Update user's rating
        updateUserRating($db, $toUserId);
        
        successResponse([
            'message' => 'Review submitted successfully'
        ]);
        
    } catch (PDOException $e) {
        errorResponse('Failed to submit review: ' . $e->getMessage(), 500);
    }
    
} elseif ($method === 'GET') {
    // Get reviews for a user or job
    $reviewId = $_GET['review_id'] ?? null;
    $jobId = $_GET['job_id'] ?? null;
    $userIdParam = $_GET['user_id'] ?? null;
    
    try {
        $db = getDB();
        
        if ($reviewId) {
            // Get single review
            $stmt = $db->prepare("
                SELECT r.*, 
                       u_from.name as from_user_name, u_from.profile_image as from_user_image,
                       u_to.name as to_user_name, u_to.profile_image as to_user_image,
                       j.title as job_title
                FROM reviews r
                JOIN users u_from ON r.from_user_id = u_from.id
                JOIN users u_to ON r.to_user_id = u_to.id
                JOIN jobs j ON r.job_id = j.id
                WHERE r.id = ?
            ");
            $stmt->execute([$reviewId]);
            $review = $stmt->fetch();
            
            if (!$review) {
                errorResponse('Review not found', 404);
            }
            
            successResponse(['review' => formatReview($review)]);
            
        } elseif ($jobId) {
            // Get reviews for a job
            $stmt = $db->prepare("
                SELECT r.*, 
                       u_from.name as from_user_name, u_from.profile_image as from_user_image,
                       u_to.name as to_user_name, u_to.profile_image as to_user_image
                FROM reviews r
                JOIN users u_from ON r.from_user_id = u_from.id
                JOIN users u_to ON r.to_user_id = u_to.id
                WHERE r.job_id = ?
                ORDER BY r.created_at DESC
            ");
            $stmt->execute([$jobId]);
            $reviews = $stmt->fetchAll();
            
            successResponse(['reviews' => array_map('formatReview', $reviews)]);
            
        } elseif ($userIdParam) {
            // Get reviews for a user
            $limit = isset($_GET['limit']) ? (int)$_GET['limit'] : 20;
            $offset = isset($_GET['offset']) ? (int)$_GET['offset'] : 0;
            
            $stmt = $db->prepare("
                SELECT r.*, 
                       u_from.name as from_user_name, u_from.profile_image as from_user_image,
                       j.title as job_title
                FROM reviews r
                JOIN users u_from ON r.from_user_id = u_from.id
                JOIN jobs j ON r.job_id = j.id
                WHERE r.to_user_id = ?
                ORDER BY r.created_at DESC
                LIMIT ? OFFSET ?
            ");
            $stmt->execute([$userIdParam, $limit, $offset]);
            $reviews = $stmt->fetchAll();
            
            // Get total count
            $countStmt = $db->prepare("SELECT COUNT(*) as total FROM reviews WHERE to_user_id = ?");
            $countStmt->execute([$userIdParam]);
            $count = $countStmt->fetch();
            
            successResponse([
                'reviews' => array_map('formatReview', $reviews),
                'total' => $count['total'],
                'limit' => $limit,
                'offset' => $offset
            ]);
            
        } else {
            errorResponse('Missing review_id, job_id, or user_id parameter', 400);
        }
        
    } catch (PDOException $e) {
        errorResponse('Failed to fetch reviews: ' . $e->getMessage(), 500);
    }
    
} else {
    errorResponse('Method not allowed', 405);
}

/**
 * Format review data for response
 */
function formatReview($review) {
    return [
        'id' => $review['id'],
        'job_id' => $review['job_id'],
        'job_title' => $review['job_title'] ?? null,
        'from_user_id' => $review['from_user_id'],
        'from_user_name' => $review['from_user_name'],
        'from_user_image' => $review['from_user_image'],
        'to_user_id' => $review['to_user_id'],
        'to_user_name' => $review['to_user_name'] ?? null,
        'to_user_image' => $review['to_user_image'] ?? null,
        'rating' => (float)$review['rating'],
        'comment' => $review['comment'],
        'created_at' => $review['created_at']
    ];
}

/**
 * Update user's average rating based on all their reviews
 */
function updateUserRating($db, $userId) {
    // Calculate new average rating
    $stmt = $db->prepare("
        SELECT AVG(rating) as avg_rating, COUNT(*) as review_count 
        FROM reviews 
        WHERE to_user_id = ?
    ");
    $stmt->execute([$userId]);
    $result = $stmt->fetch();
    
    $avgRating = $result['avg_rating'] ? round($result['avg_rating'], 1) : 0;
    $reviewCount = $result['review_count'];
    
    // Update user record
    $updateStmt = $db->prepare("
        UPDATE users 
        SET rating = ?, review_count = ? 
        WHERE id = ?
    ");
    $updateStmt->execute([$avgRating, $reviewCount, $userId]);
}
