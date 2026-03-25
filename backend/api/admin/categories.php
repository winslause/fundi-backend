<?php
/**
 * Admin Categories Management API
 * GET /api/admin/categories.php - List all categories
 * POST /api/admin/categories.php - Create category
 * PUT /api/admin/categories.php - Update category
 * DELETE /api/admin/categories.php - Delete category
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
    
    // GET - List categories
    if ($method === 'GET') {
        $includeInactive = $_GET['include_inactive'] ?? false;
        
        $sql = "SELECT * FROM categories";
        if (!$includeInactive) {
            $sql .= " WHERE is_active = 1";
        }
        $sql .= " ORDER BY name ASC";
        
        $stmt = $db->query($sql);
        $categories = $stmt->fetchAll();
        
        // Get job and fundi counts for each category
        foreach ($categories as &$cat) {
            $stmt = $db->prepare("SELECT COUNT(*) as count FROM jobs WHERE category_id = ?");
            $stmt->execute([$cat['id']]);
            $cat['job_count'] = (int)$stmt->fetch()['count'];
            
            // Note: Fundis are not directly linked to categories in the schema
            // Skills are stored as strings in fundi_skills table
            // For now, set fundi_count to 0
            $cat['fundi_count'] = 0;
        }
        
        successResponse(['categories' => $categories]);
    }
    
    // POST - Create category
    elseif ($method === 'POST') {
        // Check if this is a multipart form request (with file upload)
        $name = null;
        $icon = '🔧';
        $color = '#B87333';
        
        if (isset($_FILES['icon_image']) && $_FILES['icon_image']['error'] === UPLOAD_ERR_OK) {
            // Handle file upload - go up 3 levels from api/admin/ to get to project root
            $uploadDir = dirname(__DIR__, 3) . '/uploads/categories/';
            if (!is_dir($uploadDir)) {
                mkdir($uploadDir, 0755, true);
            }
            
            $fileTmpPath = $_FILES['icon_image']['tmp_name'];
            $fileName = $_FILES['icon_image']['name'];
            $fileSize = $_FILES['icon_image']['size'];
            $fileType = $_FILES['icon_image']['type'];
            
            // Get file extension
            $fileNameCmps = explode('.', $fileName);
            $fileExtension = strtolower(end($fileNameCmps));
            
            // Generate new file name
            $newFileName = 'cat_' . time() . '.' . $fileExtension;
            
            // Allowed extensions
            $allowedExts = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
            if (!in_array($fileExtension, $allowedExts)) {
                errorResponse('Invalid file type. Allowed: jpg, jpeg, png, gif, webp');
            }
            
            // Max file size 2MB
            if ($fileSize > 2 * 1024 * 1024) {
                errorResponse('File too large. Max size: 2MB');
            }
            
            // Move file to uploads directory
            $destPath = $uploadDir . $newFileName;
            if (move_uploaded_file($fileTmpPath, $destPath)) {
                // Set icon to the uploaded file URL
                $icon = '/uploads/categories/' . $newFileName;
            } else {
                errorResponse('Failed to upload image');
            }
            
            // Also get name from form field if present
            if (isset($_POST['name'])) {
                $name = sanitize($_POST['name']);
            }
            if (isset($_POST['color'])) {
                $color = sanitize($_POST['color']);
            }
        } else {
            // Regular JSON request
            $data = getJsonInput();
            validateRequired($data, ['name']);
            
            $name = sanitize($data['name']);
            $icon = sanitize($data['icon'] ?? '🔧');
            $color = sanitize($data['color'] ?? '#B87333');
        }
        
        // Check if name exists
        $stmt = $db->prepare("SELECT id FROM categories WHERE name = ?");
        $stmt->execute([$name]);
        if ($stmt->fetch()) {
            errorResponse('Category already exists');
        }
        
        $uniqueId = 'cat_' . time();
        
        $stmt = $db->prepare("
            INSERT INTO categories (unique_id, name, icon, color)
            VALUES (?, ?, ?, ?)
        ");
        $stmt->execute([$uniqueId, $name, $icon, $color]);
        
        successResponse(['category_id' => $db->lastInsertId()], 'Category created successfully');
    }
    
    // PUT - Update category
    elseif ($method === 'PUT') {
        // Check if this is a multipart form request (with file upload)
        $categoryId = null;
        $updates = [];
        $params = [];
        
        if (isset($_FILES['icon_image']) && $_FILES['icon_image']['error'] === UPLOAD_ERR_OK) {
            // Handle file upload - go up 3 levels from api/admin/ to get to project root
            $uploadDir = dirname(__DIR__, 3) . '/uploads/categories/';
            if (!is_dir($uploadDir)) {
                mkdir($uploadDir, 0755, true);
            }
            
            $fileTmpPath = $_FILES['icon_image']['tmp_name'];
            $fileName = $_FILES['icon_image']['name'];
            $fileSize = $_FILES['icon_image']['size'];
            $fileType = $_FILES['icon_image']['type'];
            
            // Get file extension
            $fileNameCmps = explode('.', $fileName);
            $fileExtension = strtolower(end($fileNameCmps));
            
            // Generate new file name
            $newFileName = 'cat_' . time() . '.' . $fileExtension;
            
            // Allowed extensions
            $allowedExts = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
            if (!in_array($fileExtension, $allowedExts)) {
                errorResponse('Invalid file type. Allowed: jpg, jpeg, png, gif, webp');
            }
            
            // Max file size 2MB
            if ($fileSize > 2 * 1024 * 1024) {
                errorResponse('File too large. Max size: 2MB');
            }
            
            // Move file to uploads directory
            $destPath = $uploadDir . $newFileName;
            if (move_uploaded_file($fileTmpPath, $destPath)) {
                // Add icon to updates
                $updates[] = "icon = ?";
                $params[] = '/uploads/categories/' . $newFileName;
            } else {
                errorResponse('Failed to upload image');
            }
            
            // Get category_id from form field
            if (isset($_POST['category_id'])) {
                $categoryId = (int)$_POST['category_id'];
            }
            
            // Get other fields from form
            if (isset($_POST['name'])) {
                $updates[] = "name = ?";
                $params[] = sanitize($_POST['name']);
            }
            if (isset($_POST['color'])) {
                $updates[] = "color = ?";
                $params[] = sanitize($_POST['color']);
            }
            if (isset($_POST['is_active'])) {
                $updates[] = "is_active = ?";
                $params[] = (int)$_POST['is_active'];
            }
        } else {
            // Regular JSON request
            $data = getJsonInput();
            validateRequired($data, ['category_id']);
            
            $categoryId = (int)$data['category_id'];
            
            $allowedFields = ['name', 'icon', 'color', 'is_active'];
            
            foreach ($allowedFields as $field) {
                if (isset($data[$field])) {
                    $updates[] = "$field = ?";
                    $params[] = $data[$field];
                }
            }
        }
        
        if (empty($updates)) {
            errorResponse('No fields to update');
        }
        
        if ($categoryId === null) {
            errorResponse('Category ID is required');
        }
        
        $params[] = $categoryId;
        
        $sql = "UPDATE categories SET " . implode(', ', $updates) . " WHERE id = ?";
        $stmt = $db->prepare($sql);
        $stmt->execute($params);
        
        successResponse(null, 'Category updated successfully');
    }
    
    // DELETE - Delete category
    elseif ($method === 'DELETE') {
        $data = getJsonInput();
        validateRequired($data, ['category_id']);
        
        $categoryId = (int)$data['category_id'];
        
        // Check if category has jobs
        $stmt = $db->prepare("SELECT COUNT(*) as count FROM jobs WHERE category_id = ?");
        $stmt->execute([$categoryId]);
        if ($stmt->fetch()['count'] > 0) {
            errorResponse('Cannot delete category with existing jobs. Deactivate it instead.');
        }
        
        $stmt = $db->prepare("DELETE FROM categories WHERE id = ?");
        $stmt->execute([$categoryId]);
        
        successResponse(null, 'Category deleted successfully');
    }
    
    else {
        errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Error: ' . $e->getMessage(), 500);
}
