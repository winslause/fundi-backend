<?php
/**
 * Public Categories API Endpoint
 * GET /api/categories.php - List all active categories (public access)
 * No authentication required
 */

// CORS fix - MUST be at the very top before any output
require_once dirname(__FILE__) . '/cors_handler.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Only allow GET requests
if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    errorResponse('Method not allowed. Use GET', 405);
}

try {
    $db = getDB();
    
    // Get all categories (including inactive for debugging)
    $stmt = $db->prepare("
        SELECT id, name, icon, color 
        FROM categories 
        ORDER BY name ASC
    ");
    $stmt->execute();
    $categories = $stmt->fetchAll();
    
    // If no categories found, create default ones
    if (empty($categories)) {
        $defaultCategories = [
            ['name' => 'Plumbing', 'icon' => '🔧', 'color' => '#3498db'],
            ['name' => 'Electrical', 'icon' => '⚡', 'color' => '#f1c40f'],
            ['name' => 'Carpentry', 'icon' => '🪵', 'color' => '#e67e22'],
            ['name' => 'Painting', 'icon' => '🎨', 'color' => '#9b59b6'],
            ['name' => 'Cleaning', 'icon' => '🧹', 'color' => '#1abc9c'],
            ['name' => 'Gardening', 'icon' => '🌱', 'color' => '#27ae60'],
            ['name' => 'Moving', 'icon' => '📦', 'color' => '#e74c3c'],
            ['name' => 'AC Repair', 'icon' => '❄️', 'color' => '#3498db'],
        ];
        
        $insertStmt = $db->prepare("INSERT INTO categories (name, icon, color, is_active) VALUES (?, ?, ?, 1)");
        foreach ($defaultCategories as $cat) {
            $insertStmt->execute([$cat['name'], $cat['icon'], $cat['color']]);
        }
        
        // Fetch again
        $stmt->execute();
        $categories = $stmt->fetchAll();
    }
    
    successResponse(['categories' => $categories]);
    
} catch (PDOException $e) {
    errorResponse('Database error: ' . $e->getMessage(), 500);
}
