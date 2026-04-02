<?php
/**
 * Debug Script for Job Application Issue
 * This script helps identify why job_applications table is blank
 */

header('Content-Type: text/plain');
echo "=== JOB APPLICATION DEBUG SCRIPT ===\n\n";

// Test 1: Check database connection
echo "1. Testing database connection...\n";
require_once 'config/database.php';
try {
    $db = getDB();
    if ($db) {
        echo "   ✓ Database connection successful\n";
    } else {
        echo "   ✗ Database connection failed\n";
        exit;
    }
} catch (Exception $e) {
    echo "   ✗ Database error: " . $e->getMessage() . "\n";
    exit;
}

// Test 2: Check if job_applications table exists
echo "\n2. Checking job_applications table...\n";
try {
    $stmt = $db->query("SHOW TABLES LIKE 'job_applications'");
    if ($stmt->rowCount() > 0) {
        echo "   ✓ job_applications table exists\n";
        
        // Check table structure
        $stmt = $db->query("DESCRIBE job_applications");
        $columns = $stmt->fetchAll(PDO::FETCH_COLUMN);
        echo "   Columns: " . implode(', ', $columns) . "\n";
    } else {
        echo "   ✗ job_applications table does NOT exist!\n";
        echo "   Run: mysql -u root fundi < backend/schema.sql\n";
    }
} catch (Exception $e) {
    echo "   ✗ Error checking table: " . $e->getMessage() . "\n";
}

// Test 3: Check current record count
echo "\n3. Current job_applications count...\n";
try {
    $stmt = $db->query("SELECT COUNT(*) as count FROM job_applications");
    $result = $stmt->fetch(PDO::FETCH_ASSOC);
    echo "   Records in table: " . $result['count'] . "\n";
    
    if ($result['count'] > 0) {
        echo "   Recent applications:\n";
        $stmt = $db->query("SELECT * FROM job_applications ORDER BY id DESC LIMIT 5");
        $apps = $stmt->fetchAll(PDO::FETCH_ASSOC);
        foreach ($apps as $app) {
            echo "   - ID: {$app['id']}, Job: {$app['job_id']}, Fundi: {$app['fundi_id']}, Status: {$app['status']}\n";
        }
    }
} catch (Exception $e) {
    echo "   ✗ Error: " . $e->getMessage() . "\n";
}

// Test 4: Check if there are any jobs
echo "\n4. Checking jobs table...\n";
try {
    $stmt = $db->query("SELECT COUNT(*) as count FROM jobs");
    $result = $stmt->fetch(PDO::FETCH_ASSOC);
    echo "   Total jobs: " . $result['count'] . "\n";
    
    $stmt = $db->query("SELECT COUNT(*) as count FROM jobs WHERE status = 'open'");
    $result = $stmt->fetch(PDO::FETCH_ASSOC);
    echo "   Open jobs: " . $result['count'] . "\n";
} catch (Exception $e) {
    echo "   ✗ Error: " . $e->getMessage() . "\n";
}

// Test 5: Check if there are any fundi users
echo "\n5. Checking users table...\n";
try {
    $stmt = $db->query("SELECT COUNT(*) as count FROM users WHERE role = 'fundi'");
    $result = $stmt->fetch(PDO::FETCH_ASSOC);
    echo "   Fundi users: " . $result['count'] . "\n";
} catch (Exception $e) {
    echo "   ✗ Error: " . $e->getMessage() . "\n";
}

// Test 6: Check PHP error log
echo "\n6. Checking PHP error log...\n";
$errorLog = ini_get('error_log');
if ($errorLog && file_exists($errorLog)) {
    echo "   Error log location: $errorLog\n";
    $logContent = file_get_contents($errorLog);
    if (strpos($logContent, 'Apply API') !== false) {
        echo "   ✓ Found 'Apply API' entries in error log\n";
        echo "   Last 10 Apply API entries:\n";
        $lines = explode("\n", $logContent);
        $applyLines = array_filter($lines, function($line) {
            return strpos($line, 'Apply API') !== false;
        });
        $applyLines = array_slice($applyLines, -10);
        foreach ($applyLines as $line) {
            echo "   " . substr($line, 0, 100) . "\n";
        }
    } else {
        echo "   ⚠ No 'Apply API' entries found in error log\n";
    }
} else {
    echo "   ⚠ Error log not found or not configured\n";
    echo "   Check php.ini for error_log setting\n";
}

// Test 7: Check Apache error log
echo "\n7. Checking Apache error log...\n";
$apacheLogs = [
    'C:/xampp/apache/logs/error.log',
    '/var/log/apache2/error.log',
    '/var/log/httpd/error_log'
];
$foundLog = false;
foreach ($apacheLogs as $logPath) {
    if (file_exists($logPath)) {
        echo "   Found Apache log: $logPath\n";
        $logContent = file_get_contents($logPath);
        if (strpos($logContent, 'Apply API') !== false) {
            echo "   ✓ Found 'Apply API' entries\n";
            $lines = explode("\n", $logContent);
            $applyLines = array_filter($lines, function($line) {
                return strpos($line, 'Apply API') !== false;
            });
            $applyLines = array_slice($applyLines, -10);
            foreach ($applyLines as $line) {
                echo "   " . substr($line, 0, 100) . "\n";
            }
        } else {
            echo "   ⚠ No 'Apply API' entries found\n";
        }
        $foundLog = true;
        break;
    }
}
if (!$foundLog) {
    echo "   ⚠ Apache error log not found in common locations\n";
}

// Test 8: Test direct database insert
echo "\n8. Testing direct database insert...\n";
try {
    // Get a test job and fundi
    $stmt = $db->query("SELECT id FROM jobs WHERE status = 'open' LIMIT 1");
    $job = $stmt->fetch(PDO::FETCH_ASSOC);
    
    $stmt = $db->query("SELECT id FROM users WHERE role = 'fundi' LIMIT 1");
    $fundi = $stmt->fetch(PDO::FETCH_ASSOC);
    
    if ($job && $fundi) {
        echo "   Test job ID: {$job['id']}\n";
        echo "   Test fundi ID: {$fundi['id']}\n";
        
        // Try to insert a test record
        $uniqueId = 'test_' . time();
        $stmt = $db->prepare("
            INSERT INTO job_applications (unique_id, job_id, fundi_id, proposed_bid, cover_letter, status)
            VALUES (?, ?, ?, ?, ?, ?)
        ");
        $result = $stmt->execute([$uniqueId, $job['id'], $fundi['id'], 1000, 'Test application', 'pending']);
        
        if ($result) {
            echo "   ✓ Direct insert successful!\n";
            $lastId = $db->lastInsertId();
            echo "   Inserted ID: $lastId\n";
            
            // Verify it's in the database
            $stmt = $db->prepare("SELECT * FROM job_applications WHERE id = ?");
            $stmt->execute([$lastId]);
            $record = $stmt->fetch(PDO::FETCH_ASSOC);
            if ($record) {
                echo "   ✓ Record verified in database\n";
            } else {
                echo "   ✗ Record NOT found after insert!\n";
            }
            
            // Clean up test record
            $stmt = $db->prepare("DELETE FROM job_applications WHERE id = ?");
            $stmt->execute([$lastId]);
            echo "   ✓ Test record cleaned up\n";
        } else {
            echo "   ✗ Direct insert failed!\n";
            echo "   Error: " . implode(', ', $stmt->errorInfo()) . "\n";
        }
    } else {
        echo "   ⚠ No test data available (need at least 1 open job and 1 fundi)\n";
    }
} catch (Exception $e) {
    echo "   ✗ Error: " . $e->getMessage() . "\n";
}

// Test 9: Check session configuration
echo "\n9. Checking session configuration...\n";
echo "   Session save path: " . session_save_path() . "\n";
echo "   Session name: " . session_name() . "\n";
echo "   Session status: " . session_status() . "\n";

// Test 10: Recommendations
echo "\n=== RECOMMENDATIONS ===\n";
echo "1. Check the error logs shown above for 'Apply API' messages\n";
echo "2. If no 'Apply API' messages appear, the endpoint is not being called\n";
echo "3. If messages appear but show errors, check the specific error\n";
echo "4. Test the endpoint directly: php backend/test_apply_endpoint.php\n";
echo "5. Check Flutter app logs for network errors\n";
echo "6. Verify the API URL in Flutter app matches your server\n";
echo "\n=== DEBUG COMPLETE ===\n";
