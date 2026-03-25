<?php
/**
 * Skills API Endpoint (Public)
 * Handles getting and adding skills without authentication
 * GET: Get all available skills (master list)
 * POST: Add new skill to master list
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Start session
session_start();

// Get request method
$method = $_SERVER['REQUEST_METHOD'];

// Handle preflight requests
if ($method === 'OPTIONS') {
    http_response_code(200);
    exit;
}

try {
    $db = getDB();
    
    // Route based on method
    switch ($method) {
        case 'GET':
            // Get all available skills (master list) - public, no auth required
            getAllSkills($db);
            break;
            
        case 'POST':
            // Add new skill to master list - requires authentication
            addNewSkill($db);
            break;
            
        default:
            errorResponse('Method not allowed', 405);
    }
    
} catch (PDOException $e) {
    errorResponse('Database error: ' . $e->getMessage(), 500);
}

/**
 * Get all available skills from master list
 */
function getAllSkills($db) {
    $stmt = $db->prepare("
        SELECT id, name, category, is_active 
        FROM skills 
        WHERE is_active = TRUE 
        ORDER BY category, name
    ");
    $stmt->execute();
    $skills = $stmt->fetchAll();
    
    successResponse($skills);
}

/**
 * Add new skill to master list
 * Requires authentication
 */
function addNewSkill($db) {
    // Check if user is logged in
    if (!isset($_SESSION['user_id'])) {
        errorResponse('Authentication required to add skills', 401);
    }
    
    // Get JSON input
    $input = json_decode(file_get_contents('php://input'), true);
    
    if (!isset($input['name']) || empty(trim($input['name']))) {
        errorResponse('Skill name is required', 400);
    }
    
    $skillName = trim($input['name']);
    $category = $input['category'] ?? 'General';
    
    // Check if skill already exists
    $stmt = $db->prepare("SELECT id, name FROM skills WHERE LOWER(name) = LOWER(?)");
    $stmt->execute([$skillName]);
    
    if ($stmt->fetch()) {
        // Return the existing skill
        successResponse([
            'id' => $stmt->fetch()['id'],
            'name' => $skillName,
            'category' => $category,
            'message' => 'Skill already exists'
        ]);
        return;
    }
    
    // Insert new skill
    $stmt = $db->prepare("INSERT INTO skills (name, category, is_active) VALUES (?, ?, TRUE)");
    $stmt->execute([$skillName, $category]);
    
    $newSkillId = $db->lastInsertId();
    
    successResponse([
        'id' => $newSkillId,
        'name' => $skillName,
        'category' => $category,
        'message' => 'Skill added successfully'
    ]);
}
