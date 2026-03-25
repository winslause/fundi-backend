<?php
/**
 * Fundi Skills API Endpoint
 * Handles skills management for fundis:
 * - GET: Get all available skills (master list)
 * - GET: Get fundi's current skills
 * - POST: Add new skill to master list
 * - PUT: Update fundi's skills
 */

require_once dirname(__DIR__, 2) . '/config/database.php';
require_once dirname(__DIR__, 2) . '/config/helpers.php';

// Enable CORS
enableCORS();

// Start session for authentication
session_start();

// Get request method
$method = $_SERVER['REQUEST_METHOD'];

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
    
    // Route based on method and action
    $action = $_GET['action'] ?? '';
    
    switch ($method) {
        case 'GET':
            if ($action === 'my_skills') {
                // Get fundi's current skills
                getFundiSkills($db, $userId);
            } else {
                // Get all available skills (master list)
                getAllSkills($db);
            }
            break;
            
        case 'POST':
            // Add new skill to master list
            addNewSkill($db);
            break;
            
        case 'PUT':
            // Update fundi's skills
            updateFundiSkills($db, $userId);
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
 * Get fundi's current skills
 */
function getFundiSkills($db, $userId) {
    $stmt = $db->prepare("
        SELECT skill 
        FROM fundi_skills 
        WHERE fundi_id = ?
    ");
    $stmt->execute([$userId]);
    $skills = $stmt->fetchAll();
    
    // Extract just the skill names
    $skillNames = array_map(function($s) {
        return $s['skill'];
    }, $skills);
    
    successResponse($skillNames);
}

/**
 * Add new skill to master list
 * Used when a fundi wants to add a skill that's not in the list
 */
function addNewSkill($db) {
    // Get JSON input
    $input = json_decode(file_get_contents('php://input'), true);
    
    if (!isset($input['name']) || empty(trim($input['name']))) {
        errorResponse('Skill name is required', 400);
    }
    
    $skillName = trim($input['name']);
    $category = $input['category'] ?? 'General';
    
    // Check if skill already exists
    $stmt = $db->prepare("SELECT id FROM skills WHERE name = ?");
    $stmt->execute([$skillName]);
    
    if ($stmt->fetch()) {
        errorResponse('Skill already exists', 400);
    }
    
    // Insert new skill
    $stmt = $db->prepare("INSERT INTO skills (name, category) VALUES (?, ?)");
    $stmt->execute([$skillName, $category]);
    
    $newSkillId = $db->lastInsertId();
    
    successResponse([
        'id' => $newSkillId,
        'name' => $skillName,
        'category' => $category,
        'message' => 'Skill added successfully'
    ]);
}

/**
 * Update fundi's skills
 * Replaces all existing skills with the new list
 */
function updateFundiSkills($db, $userId) {
    // Get JSON input
    $input = json_decode(file_get_contents('php://input'), true);
    
    if (!isset($input['skills']) || !is_array($input['skills'])) {
        errorResponse('Skills array is required', 400);
    }
    
    $skills = $input['skills'];
    
    // Validate skills exist in master list or add them
    $validSkills = [];
    foreach ($skills as $skillName) {
        $skillName = trim($skillName);
        if (empty($skillName)) continue;
        
        // Check if skill exists in master list
        $stmt = $db->prepare("SELECT name FROM skills WHERE name = ?");
        $stmt->execute([$skillName]);
        
        if ($stmt->fetch()) {
            $validSkills[] = $skillName;
        } else {
            // Add to master list automatically
            $stmt = $db->prepare("INSERT IGNORE INTO skills (name, category) VALUES (?, 'General')");
            $stmt->execute([$skillName]);
            $validSkills[] = $skillName;
        }
    }
    
    // Begin transaction
    $db->beginTransaction();
    
    try {
        // Remove all existing skills for this fundi
        $stmt = $db->prepare("DELETE FROM fundi_skills WHERE fundi_id = ?");
        $stmt->execute([$userId]);
        
        // Add new skills
        if (!empty($validSkills)) {
            $stmt = $db->prepare("INSERT INTO fundi_skills (fundi_id, skill) VALUES (?, ?)");
            foreach ($validSkills as $skill) {
                $stmt->execute([$userId, $skill]);
            }
        }
        
        // Commit transaction
        $db->commit();
        
        successResponse([
            'skills' => $validSkills,
            'message' => 'Skills updated successfully'
        ]);
        
    } catch (Exception $e) {
        // Rollback on error
        $db->rollBack();
        errorResponse('Failed to update skills: ' . $e->getMessage(), 500);
    }
}
