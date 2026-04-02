<?php
/**
 * Client Jobs API Endpoint
 * Handles posting and managing jobs for clients
 * POST /api/client/jobs.php
 */

// CORS fix - MUST be at the very top before any output
require_once dirname(__FILE__) . '/../cors_handler.php';

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Handle preflight requests
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

// Get request method
$method = $_SERVER['REQUEST_METHOD'];

try {
    // Check if user is logged in
    if (!isLoggedIn()) {
        errorResponse('Authentication required. Please log in', 401);
    }
    
    $user = getCurrentUser();
    $userId = $user['id'];
    
    // Verify user is a client
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$userId]);
    $userData = $stmt->fetch();
    
    if (!$userData || $userData['role'] !== 'client') {
        errorResponse('Access denied. Client account required', 403);
    }
    
    if ($method === 'POST') {
        // Check if this is a multipart form upload (for job with images)
        $isMultipart = !empty($_FILES) && isset($_FILES['image_0']);
        
        if ($isMultipart) {
            handleJobWithImages($db, $userId);
        } else {
            // Check for base64 images (Flutter Web)
            $input = json_decode(file_get_contents('php://input'), true);
            $hasBase64Images = $input && isset($input['images_base64']) && is_array($input['images_base64']);
            
            if ($hasBase64Images) {
                handleJobWithBase64Images($db, $userId, $input);
            } else {
                handleJobWithoutImages($db, $userId);
            }
        }
    } elseif ($method === 'GET') {
        // Get client's jobs
        getClientJobs($db, $userId);
    } else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Database error: ' . $e->getMessage(), 500);
}

/**
 * Handle job posting with images
 */
function handleJobWithImages($db, $userId) {
    // Get form data
    $title = sanitize($_POST['title'] ?? '');
    $description = sanitize($_POST['description'] ?? '');
    
    // Handle category_id - could be numeric string or string like "cat_1"
    $categoryIdRaw = $_POST['category_id'] ?? '0';
    // If it's a string like "cat_1", extract the numeric part
    if (is_string($categoryIdRaw) && preg_match('/(\d+)/', $categoryIdRaw, $matches)) {
        $categoryId = intval($matches[1]);
    } else {
        $categoryId = intval($categoryIdRaw);
    }
    
    $budget = floatval($_POST['budget'] ?? 0);
    $location = sanitize($_POST['location'] ?? '');
    $requiredSkills = $_POST['required_skills'] ?? null;
    
    // Debug: Log what was received
    error_log("Multipart - title: '$title', description: '$description', categoryId: $categoryId, budget: $budget, location: '$location'");
    
    // Validate required fields - be more lenient
    // Use strlen to check for empty strings, not empty() which returns true for '0'
    if (strlen(trim($title)) === 0 || strlen(trim($description)) === 0 || $categoryId <= 0 || $budget <= 0 || strlen(trim($location)) === 0) {
        errorResponse('All required fields must be filled. title:' . strlen(trim($title)) . ' cat:' . $categoryId . ' budget:' . $budget);
    }
    
    // Parse required skills if provided
    $skillsArray = [];
    if ($requiredSkills) {
        $skillsArray = json_decode($requiredSkills, true) ?? [];
    }
    
    // Generate unique ID for job
    $uniqueId = generateUniqueId('job');
    
    // Handle image uploads (max 3)
    $imageUrls = [];
    for ($i = 0; $i < 3; $i++) {
        $fileKey = 'image_' . $i;
        if (isset($_FILES[$fileKey]) && $_FILES[$fileKey]['error'] === UPLOAD_ERR_OK) {
            $imageUrl = uploadJobImage($_FILES[$fileKey], $uniqueId, $i);
            if ($imageUrl) {
                $imageUrls[] = $imageUrl;
            }
        }
    }
    
    // Handle video upload (1 video only - cannot have both images and video)
    $videoUrl = null;
    if (isset($_FILES['video']) && $_FILES['video']['error'] === UPLOAD_ERR_OK && empty($imageUrls)) {
        // Only allow video if no images are uploaded
        $videoUrl = uploadJobVideo($_FILES['video'], $uniqueId);
    }
    
    // Store attachments - either images or video
    $attachments = empty($imageUrls) ? ($videoUrl ? [$videoUrl] : []) : $imageUrls;
    
    // Insert job into database
    $stmt = $db->prepare("
        INSERT INTO jobs (unique_id, title, description, category_id, client_id, budget, location, required_skills, attachments, status)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'open')
    ");
    
    $stmt->execute([
        $uniqueId,
        $title,
        $description,
        $categoryId,
        $userId,
        $budget,
        $location,
        json_encode($skillsArray),
        json_encode($imageUrls)
    ]);
    
    $jobId = $db->lastInsertId();
    
    // Update client jobs count
    $updateStmt = $db->prepare("UPDATE clients SET jobs_posted = jobs_posted + 1 WHERE user_id = ?");
    $updateStmt->execute([$userId]);
    
    successResponse([
        'job' => [
            'id' => $jobId,
            'unique_id' => $uniqueId,
            'title' => $title,
            'description' => $description,
            'category_id' => $categoryId,
            'budget' => $budget,
            'location' => $location,
            'required_skills' => $skillsArray,
            'attachments' => $imageUrls,
            'status' => 'open'
        ]
    ], 'Job posted successfully');
}

/**
 * Handle job posting with base64 images (for Flutter Web)
 */
function handleJobWithBase64Images($db, $userId, $input) {
    $title = sanitize($input['title'] ?? '');
    $description = sanitize($input['description'] ?? '');
    
    // Handle category_id - could be numeric string or string like "cat_1"
    $categoryIdRaw = $input['category_id'] ?? '0';
    if (is_string($categoryIdRaw) && preg_match('/(\d+)/', $categoryIdRaw, $matches)) {
        $categoryId = intval($matches[1]);
    } else {
        $categoryId = intval($categoryIdRaw);
    }
    
    $budget = floatval($input['budget'] ?? 0);
    $location = sanitize($input['location'] ?? '');
    $requiredSkills = $input['required_skills'] ?? [];
    $imagesBase64 = $input['images_base64'] ?? [];
    
    // Validate required fields
    if (strlen(trim($title)) === 0 || strlen(trim($description)) === 0 || $categoryId <= 0 || $budget <= 0 || strlen(trim($location)) === 0) {
        errorResponse('All required fields must be filled.');
    }
    
    // Generate unique ID for job
    $uniqueId = generateUniqueId('job');
    
    // Handle base64 image uploads (max 3)
    $imageUrls = [];
    $maxImages = min(count($imagesBase64), 3);
    
    for ($i = 0; $i < $maxImages; $i++) {
        $base64Data = $imagesBase64[$i];
        // Remove data URL prefix if present (e.g., "data:image/jpeg;base64,")
        if (strpos($base64Data, 'data:') !== false) {
            $base64Data = preg_replace('/^data:image\/\w+;base64,/', '', $base64Data);
        }
        
        $imageData = base64_decode($base64Data);
        if ($imageData === false) {
            continue;
        }
        
        // Determine file type
        $finfo = new finfo(FILEINFO_MIME_TYPE);
        $mimeType = $finfo->buffer($imageData);
        
        $allowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
        if (!in_array($mimeType, $allowedTypes)) {
            continue;
        }
        
        // Set appropriate extension
        $extension = 'jpg';
        if ($mimeType === 'image/png') $extension = 'png';
        elseif ($mimeType === 'image/gif') $extension = 'gif';
        elseif ($mimeType === 'image/webp') $extension = 'webp';
        
        // Create upload directory
        $uploadDir = dirname(__DIR__, 3) . '/uploads/jobs/';
        if (!is_dir($uploadDir)) {
            mkdir($uploadDir, 0755, true);
        }
        
        // Generate filename
        $newFilename = $uniqueId . '_' . $i . '.' . $extension;
        $uploadPath = $uploadDir . $newFilename;
        
        // Save the image file
        if (file_put_contents($uploadPath, $imageData) !== false) {
            $imageUrls[] = '/uploads/jobs/' . $newFilename;
        }
    }
    
    // Insert job into database
    $stmt = $db->prepare("
        INSERT INTO jobs (unique_id, title, description, category_id, client_id, budget, location, required_skills, attachments, status)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'open')
    ");
    
    $stmt->execute([
        $uniqueId,
        $title,
        $description,
        $categoryId,
        $userId,
        $budget,
        $location,
        json_encode($requiredSkills),
        json_encode($imageUrls)
    ]);
    
    $jobId = $db->lastInsertId();
    
    // Update client jobs count
    $updateStmt = $db->prepare("UPDATE clients SET jobs_posted = jobs_posted + 1 WHERE user_id = ?");
    $updateStmt->execute([$userId]);
    
    successResponse([
        'job' => [
            'id' => $jobId,
            'unique_id' => $uniqueId,
            'title' => $title,
            'description' => $description,
            'category_id' => $categoryId,
            'budget' => $budget,
            'location' => $location,
            'required_skills' => $requiredSkills,
            'attachments' => $imageUrls,
            'status' => 'open'
        ]
    ], 'Job posted successfully');
}

/**
 * Handle job posting without images
 */
function handleJobWithoutImages($db, $userId) {
    // Get JSON input
    $input = json_decode(file_get_contents('php://input'), true);
    
    if (!$input) {
        errorResponse('Invalid input - no data received');
    }
    
    // Debug: Log what was received
    error_log('Received input: ' . print_r($input, true));
    
    $title = sanitize($input['title'] ?? '');
    $description = sanitize($input['description'] ?? '');
    
    // Handle category_id - could be numeric string or string like "cat_1"
    $categoryIdRaw = $input['category_id'] ?? '0';
    // If it's a string like "cat_1", extract the numeric part
    if (is_string($categoryIdRaw) && preg_match('/(\d+)/', $categoryIdRaw, $matches)) {
        $categoryId = intval($matches[1]);
    } else {
        $categoryId = intval($categoryIdRaw);
    }
    
    $budget = floatval($input['budget'] ?? 0);
    $location = sanitize($input['location'] ?? '');
    $requiredSkills = $input['required_skills'] ?? [];
    
    // Debug: Log the parsed values
    error_log("Parsed values - title: '$title', description: '$description', categoryId: $categoryId, budget: $budget, location: '$location'");
    
    // Validate required fields - be more lenient
    // Use strlen to check for empty strings, not empty() which returns true for '0'
    if (strlen(trim($title)) === 0 || strlen(trim($description)) === 0 || $categoryId <= 0 || $budget <= 0 || strlen(trim($location)) === 0) {
        errorResponse('All required fields must be filled. title:' . strlen(trim($title)) . ' desc:' . strlen(trim($description)) . ' cat:' . $categoryId . ' budget:' . $budget . ' loc:' . strlen(trim($location)));
    }
    
    // Generate unique ID for job
    $uniqueId = generateUniqueId('job');
    
    // Insert job into database
    $stmt = $db->prepare("
        INSERT INTO jobs (unique_id, title, description, category_id, client_id, budget, location, required_skills, status)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'open')
    ");
    
    $stmt->execute([
        $uniqueId,
        $title,
        $description,
        $categoryId,
        $userId,
        $budget,
        $location,
        json_encode($requiredSkills)
    ]);
    
    $jobId = $db->lastInsertId();
    
    // Update client jobs count
    $updateStmt = $db->prepare("UPDATE clients SET jobs_posted = jobs_posted + 1 WHERE user_id = ?");
    $updateStmt->execute([$userId]);
    
    successResponse([
        'job' => [
            'id' => $jobId,
            'unique_id' => $uniqueId,
            'title' => $title,
            'description' => $description,
            'category_id' => $categoryId,
            'budget' => $budget,
            'location' => $location,
            'required_skills' => $requiredSkills,
            'status' => 'open'
        ]
    ], 'Job posted successfully');
}

/**
 * Get all jobs for this client
 */
function getClientJobs($db, $userId) {
    // Debug: log the userId being used
    error_log("getClientJobs called with userId: $userId");
    
    $stmt = $db->prepare("
        SELECT j.*, cat.name as category_name, cat.icon as category_icon
        FROM jobs j
        JOIN categories cat ON j.category_id = cat.id
        WHERE j.client_id = ?
        ORDER BY j.posted_at DESC
    ");
    $stmt->execute([$userId]);
    $jobs = $stmt->fetchAll();
    
    // Debug: log the number of jobs found
    error_log("Found " . count($jobs) . " jobs for user $userId");
    
    foreach ($jobs as &$job) {
        $job['required_skills'] = jsonToArray($job['required_skills']);
        $job['attachments'] = jsonToArray($job['attachments']);
        $job['budget'] = (float)$job['budget'];
        $job['is_featured'] = (bool)$job['is_featured'];
    }
    
    successResponse(['jobs' => $jobs]);
}

/**
 * Upload job image
 */
function uploadJobImage($file, $jobUniqueId, $index) {
    $allowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
    
    // Validate file type
    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mimeType = finfo_file($finfo, $file['tmp_name']);
    finfo_close($finfo);
    
    if (!in_array($mimeType, $allowedTypes)) {
        return null;
    }
    
    // Validate file size (max 2MB)
    if ($file['size'] > 2 * 1024 * 1024) {
        return null;
    }
    
    // Create upload directory - go up 3 levels from api/client/ to get to project root
    $uploadDir = dirname(__DIR__, 3) . '/uploads/jobs/';
    if (!is_dir($uploadDir)) {
        mkdir($uploadDir, 0755, true);
    }
    
    // Generate filename
    $extension = pathinfo($file['name'], PATHINFO_EXTENSION);
    $newFilename = $jobUniqueId . '_' . $index . '.' . $extension;
    $uploadPath = $uploadDir . $newFilename;
    
    // Move uploaded file
    if (!move_uploaded_file($file['tmp_name'], $uploadPath)) {
        return null;
    }
    
    return '/uploads/jobs/' . $newFilename;
}

/**
 * Upload job video
 */
function uploadJobVideo($file, $jobUniqueId) {
    $allowedTypes = ['video/mp4', 'video/mpeg', 'video/quicktime', 'video/webm', 'video/x-msvideo'];
    
    // Validate file type
    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mimeType = finfo_file($finfo, $file['tmp_name']);
    finfo_close($finfo);
    
    if (!in_array($mimeType, $allowedTypes)) {
        return null;
    }
    
    // Validate file size (max 50MB for video)
    if ($file['size'] > 50 * 1024 * 1024) {
        return null;
    }
    
    // Create upload directory
    $uploadDir = dirname(__DIR__, 3) . '/uploads/videos/';
    if (!is_dir($uploadDir)) {
        mkdir($uploadDir, 0755, true);
    }
    
    // Generate filename
    $extension = pathinfo($file['name'], PATHINFO_EXTENSION);
    $newFilename = $jobUniqueId . '_video.' . $extension;
    $uploadPath = $uploadDir . $newFilename;
    
    // Move uploaded file
    if (!move_uploaded_file($file['tmp_name'], $uploadPath)) {
        return null;
    }
    
    return '/uploads/videos/' . $newFilename;
}
