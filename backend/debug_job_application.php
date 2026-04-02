<?php
/**
 * Debug Script for Job Application Issue
 * Run this to diagnose why job_applications table is blank
 */

header('Content-Type: application/json');

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/config/helpers.php';

$results = [];
$errors = [];

try {
    // Test 1: Database Connection
    $results['step_1'] = 'Testing database connection...';
    $db = getDB();
    if ($db) {
        $results['step_1'] = '✓ Database connection successful';
    } else {
        $errors[] = 'Database connection failed';
    }

    // Test 2: Check if job_applications table exists
    $results['step_2'] = 'Checking job_applications table...';
    $tableCheck = $db->query("SHOW TABLES LIKE 'job_applications'");
    if ($tableCheck->rowCount() > 0) {
        $results['step_2'] = '✓ job_applications table exists';
    } else {
        $errors[] = 'job_applications table does not exist';
    }

    // Test 3: Check table structure
    $results['step_3'] = 'Checking table structure...';
    $columns = $db->query("DESCRIBE job_applications")->fetchAll();
    $results['step_3'] = '✓ Table has ' . count($columns) . ' columns';
    $results['columns'] = array_column($columns, 'Field');

    // Test 4: Check current record count
    $results['step_4'] = 'Checking current records...';
    $countStmt = $db->query("SELECT COUNT(*) as count FROM job_applications");
    $count = $countStmt->fetch()['count'];
    $results['step_4'] = "Current records: $count";

    // Test 5: Check if there are any jobs
    $results['step_5'] = 'Checking jobs table...';
    $jobsStmt = $db->query("SELECT COUNT(*) as count FROM jobs");
    $jobCount = $jobsStmt->fetch()['count'];
    $results['step_5'] = "Total jobs: $jobCount";

    // Test 6: Check if there are any fundi users
    $results['step_6'] = 'Checking fundi users...';
    $fundiStmt = $db->query("SELECT COUNT(*) as count FROM users WHERE role = 'fundi'");
    $fundiCount = $fundiStmt->fetch()['count'];
    $results['step_6'] = "Total fundis: $fundiCount";

    // Test 7: Test transaction handling
    $results['step_7'] = 'Testing transaction handling...';
    try {
        $db->beginTransaction();
        $testStmt = $db->prepare("SELECT 1 as test");
        $testStmt->execute();
        $testResult = $testStmt->fetch();
        $db->rollBack();
        $results['step_7'] = '✓ Transaction handling works';
    } catch (Exception $e) {
        $errors[] = 'Transaction test failed: ' . $e->getMessage();
    }

    // Test 8: Test INSERT with rollback
    $results['step_8'] = 'Testing INSERT operation...';
    try {
        $db->beginTransaction();
        
        // Get a test job and fundi
        $testJob = $db->query("SELECT id FROM jobs LIMIT 1")->fetch();
        $testFundi = $db->query("SELECT id FROM users WHERE role = 'fundi' LIMIT 1")->fetch();
        
        if ($testJob && $testFundi) {
            $testUniqueId = 'test_' . time();
            $testStmt = $db->prepare("
                INSERT INTO job_applications (unique_id, job_id, fundi_id, proposed_bid, cover_letter, status)
                VALUES (?, ?, ?, ?, ?, 'pending')
            ");
            $testStmt->execute([$testUniqueId, $testJob['id'], $testFundi['id'], 100.00, 'Test']);
            
            // Verify the insert
            $verifyStmt = $db->prepare("SELECT * FROM job_applications WHERE unique_id = ?");
            $verifyStmt->execute([$testUniqueId]);
            $verifyResult = $verifyStmt->fetch();
            
            if ($verifyResult) {
                $results['step_8'] = '✓ INSERT operation works (verified)';
            } else {
                $errors[] = 'INSERT succeeded but record not found';
            }
            
            // Rollback the test
            $db->rollBack();
            $results['step_8'] .= ' (rolled back)';
        } else {
            $results['step_8'] = '⚠ Skipped - no test data available';
        }
    } catch (Exception $e) {
        $errors[] = 'INSERT test failed: ' . $e->getMessage();
        $db->rollBack();
    }

    // Test 9: Check for recent applications (last 24 hours)
    $results['step_9'] = 'Checking recent applications...';
    $recentStmt = $db->query("
        SELECT COUNT(*) as count 
        FROM job_applications 
        WHERE applied_at >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
    ");
    $recentCount = $recentStmt->fetch()['count'];
    $results['step_9'] = "Applications in last 24h: $recentCount";

    // Test 10: Check for any error logs
    $results['step_10'] = 'Checking error logs...';
    $logFile = __DIR__ . '/error.log';
    if (file_exists($logFile)) {
        $logContent = file_get_contents($logFile);
        $applyErrors = preg_grep('/Apply API:/', explode("\n", $logContent));
        $results['step_10'] = 'Found ' . count($applyErrors) . ' Apply API log entries';
        if (count($applyErrors) > 0) {
            $results['recent_logs'] = array_slice($applyErrors, -5);
        }
    } else {
        $results['step_10'] = 'No error.log file found';
    }

} catch (Exception $e) {
    $errors[] = 'Unexpected error: ' . $e->getMessage();
}

$response = [
    'success' => empty($errors),
    'results' => $results,
    'errors' => $errors,
    'timestamp' => date('Y-m-d H:i:s')
];

echo json_encode($response, JSON_PRETTY_PRINT);
