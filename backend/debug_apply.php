<?php
/**
 * Debug Script for Job Applications
 * Run this to diagnose why job_applications table is blank
 */

header('Content-Type: text/plain');
echo "Job Applications Debug Script\n";
echo "=============================\n\n";

// Database configuration
$servername = "localhost";
$username = "root";
$password = "";
$dbname = "fundi";

try {
    // Connect to database
    $conn = new mysqli($servername, $username, $password, $dbname);
    
    if ($conn->connect_error) {
        die("Connection failed: " . $conn->connect_error);
    }
    
    echo "✓ Connected to database '$dbname'\n\n";
    
    // Check if job_applications table exists
    echo "1. Checking if job_applications table exists...\n";
    $result = $conn->query("SHOW TABLES LIKE 'job_applications'");
    if ($result->num_rows > 0) {
        echo "   ✓ job_applications table exists\n\n";
    } else {
        echo "   ✗ job_applications table DOES NOT exist!\n";
        echo "   Solution: Run recreate_db.php to recreate the database\n\n";
        exit;
    }
    
    // Check table structure
    echo "2. Checking job_applications table structure...\n";
    $result = $conn->query("DESCRIBE job_applications");
    if ($result) {
        echo "   Table structure:\n";
        while ($row = $result->fetch_assoc()) {
            echo "   - {$row['Field']} ({$row['Type']}) {$row['Null']} {$row['Key']}\n";
        }
        echo "\n";
    }
    
    // Count existing records
    echo "3. Counting existing records in job_applications...\n";
    $result = $conn->query("SELECT COUNT(*) as count FROM job_applications");
    $row = $result->fetch_assoc();
    echo "   Total records: {$row['count']}\n\n";
    
    // Check if there are any jobs
    echo "4. Checking jobs table...\n";
    $result = $conn->query("SELECT COUNT(*) as count FROM jobs");
    $row = $result->fetch_assoc();
    echo "   Total jobs: {$row['count']}\n";
    
    $result = $conn->query("SELECT COUNT(*) as count FROM jobs WHERE status = 'open'");
    $row = $result->fetch_assoc();
    echo "   Open jobs: {$row['count']}\n\n";
    
    // Check if there are any fundis
    echo "5. Checking users table for fundis...\n";
    $result = $conn->query("SELECT COUNT(*) as count FROM users WHERE role = 'fundi'");
    $row = $result->fetch_assoc();
    echo "   Total fundis: {$row['count']}\n\n";
    
    // Check for any recent errors in PHP error log
    echo "6. Checking PHP error log...\n";
    $errorLog = ini_get('error_log');
    if ($errorLog && file_exists($errorLog)) {
        $errors = file_get_contents($errorLog);
        $recentErrors = array_slice(explode("\n", $errors), -20);
        echo "   Recent errors (last 20 lines):\n";
        foreach ($recentErrors as $error) {
            if (!empty($error)) {
                echo "   $error\n";
            }
        }
    } else {
        echo "   Error log not found or not accessible\n";
    }
    
    echo "\n";
    echo "7. Testing INSERT into job_applications...\n";
    
    // Get a test job and fundi
    $jobResult = $conn->query("SELECT id FROM jobs WHERE status = 'open' LIMIT 1");
    $fundiResult = $conn->query("SELECT id FROM users WHERE role = 'fundi' LIMIT 1");
    
    if ($jobResult->num_rows > 0 && $fundiResult->num_rows > 0) {
        $job = $jobResult->fetch_assoc();
        $fundi = $fundiResult->fetch_assoc();
        
        $testUniqueId = 'test_' . time();
        $stmt = $conn->prepare("INSERT INTO job_applications (unique_id, job_id, fundi_id, proposed_bid, cover_letter, status) VALUES (?, ?, ?, ?, ?, 'pending')");
        $stmt->bind_param("sidds", $testUniqueId, $job['id'], $fundi['id'], 1000.00, "Test cover letter");
        
        if ($stmt->execute()) {
            echo "   ✓ Test INSERT successful!\n";
            echo "   Test record ID: " . $stmt->insert_id . "\n";
            
            // Clean up test record
            $conn->query("DELETE FROM job_applications WHERE unique_id = '$testUniqueId'");
            echo "   ✓ Test record cleaned up\n";
        } else {
            echo "   ✗ Test INSERT failed: " . $stmt->error . "\n";
        }
    } else {
        echo "   ⚠ Cannot test INSERT - no open jobs or fundis found\n";
    }
    
    echo "\n";
    echo "=============================\n";
    echo "Debug complete!\n";
    echo "=============================\n";
    
} catch (Exception $e) {
    echo "\n✗ Error: " . $e->getMessage() . "\n";
}
?>
