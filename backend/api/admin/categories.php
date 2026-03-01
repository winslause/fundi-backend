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

try {
    // Verify admin
    $headers = getallheaders();
    $token = $headers['Authorization'] ?? $headers['authorization'] ?? null;
    
    if (!$token) {
        errorResponse('Authorization token required', 401);
    }
    
    $token = str_replace('Bearer ', '', $token);
    $tokenData = json_decode(base64_decode($token), true);
    
    if (!$tokenData || !isset($tokenData['user_id'])) {
        errorResponse('Invalid token', 401);
    }
    
    $db = getDB();
    $stmt = $db->prepare("SELECT role FROM users WHERE id = ?");
    $stmt->execute([$tokenData['user_id']]);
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
        }
        
        successResponse(['categories' => $categories]);
    }
    
    // POST - Create category
    elseif ($method === 'POST') {
        $data = getJsonInput();
        validateRequired($data, ['name']);
        
        $name = sanitize($data['name']);
        $icon = sanitize($data['icon'] ?? '🔧');
        $color = sanitize($data['color'] ?? '#B87333');
        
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
        $data = getJsonInput();
        validateRequired($data, ['category_id']);
        
        $categoryId = (int)$data['category_id'];
        $updates = [];
        $params = [];
        
        $allowedFields = ['name', 'icon', 'color', 'is_active'];
        
        foreach ($allowedFields as $field) {
            if (isset($data[$field])) {
                $updates[] = "$field = ?";
                $params[] = $data[$field];
            }
        }
        
        if (empty($updates)) {
            errorResponse('No fields to update');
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
