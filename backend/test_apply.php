<?php
/**
 * Test Script for Job Application API
 * Run this to test the apply endpoint directly
 */

header('Content-Type: text/plain');
echo "Job Application API Test\n";
echo "========================\n\n";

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
    
    echo "✓ Connected to database\n\n";
    
    // Get a test job
    echo "1. Getting a test job...\n";
    $jobResult = $conn->query("SELECT id, title, status FROM jobs WHERE status = 'open' LIMIT 1");
    if ($jobResult->num_rows === 0) {
        echo "   ✗ No open jobs found. Please create a job first.\n";
        exit;
    }
    $job = $jobResult->fetch_assoc();
    echo "   ✓ Found job: ID={$job['id']}, Title={$job['title']}\n\n";
    
    // Get a test fundi
    echo "2. Getting a test fundi...\n";
    $fundiResult = $conn->query("SELECT id, name, email FROM users WHERE role = 'fundi' LIMIT 1");
    if ($fundiResult->num_rows === 0) {
        echo "   ✗ No fundis found. Please create a fundi first.\n";
        exit;
    }
    $fundi = $fundiResult->fetch_assoc();
    echo "   ✓ Found fundi: ID={$fundi['id']}, Name={$fundi['name']}\n\n";
    
    // Check if already applied
    echo "3. Checking if fundi already applied...\n";
    $stmt = $conn->prepare("SELECT id FROM job_applications WHERE job_id = ? AND fundi_id = ?");
    $stmt->bind_param("ii", $job['id'], $fundi['id']);
    $stmt->execute();
    $result = $stmt->get_result();
    if ($result->num_rows > 0) {
        echo "   ⚠ Fundi already applied for this job\n\n";
    } else {
        echo "   ✓ No existing application found\n\n";
    }
    
    // Test direct INSERT
    echo "4. Testing direct INSERT into job_applications...\n";
    $testUniqueId = 'test_' . time();
    $proposedBid = 1500.00;
    $coverLetter = "This is a test cover letter for debugging purposes.";
    
    $stmt = $conn->prepare("INSERT INTO job_applications (unique_id, job_id, fundi_id, proposed_bid, cover_letter, status) VALUES (?, ?, ?, ?, ?, 'pending')");
    $stmt->bind_param("sidds", $testUniqueId, $job['id'], $fundi['id'], $proposedBid, $coverLetter);
    
    if ($stmt->execute()) {
        $applicationId = $stmt->insert_id;
        echo "   ✓ INSERT successful!\n";
        echo "   Application ID: $applicationId\n";
        echo "   Unique ID: $testUniqueId\n\n";
        
        // Verify the record was inserted
        echo "5. Verifying the record...\n";
        $verifyStmt = $conn->prepare("SELECT * FROM job_applications WHERE id = ?");
        $verifyStmt->bind_param("i", $applicationId);
        $verifyStmt->execute();
        $verifyResult = $verifyStmt->get_result();
        if ($verifyResult->num_rows > 0) {
            $app = $verifyResult->fetch_assoc();
            echo "   ✓ Record verified!\n";
            echo "   - ID: {$app['id']}\n";
            echo "   - Unique ID: {$app['unique_id']}\n";
            echo "   - Job ID: {$app['job_id']}\n";
            echo "   - Fundi ID: {$app['fundi_id']}\n";
            echo "   - Proposed Bid: {$app['proposed_bid']}\n";
            echo "   - Cover Letter: {$app['cover_letter']}\n";
            echo "   - Status: {$app['status']}\n";
            echo "   - Applied At: {$app['applied_at']}\n\n";
        } else {
            echo "   ✗ Record not found after INSERT!\n\n";
        }
        
        // Clean up test record
        echo "6. Cleaning up test record...\n";
        $conn->query("DELETE FROM job_applications WHERE id = $applicationId");
        echo "   ✓ Test record deleted\n\n";
        
    } else {
        echo "   ✗ INSERT failed: " . $stmt->error . "\n\n";
    }
    
    // Test the actual API endpoint
    echo "7. Testing the API endpoint...\n";
    echo "   To test the API endpoint, you need to:\n";
    echo "   a) Log in as a fundi through the Flutter app\n";
    echo "   b) Apply for a job\n";
    echo "   c) Check the PHP error log for debug messages\n\n";
    
    echo "   The apply.php endpoint logs debug messages to the PHP error log.\n";
    echo "   Look for messages starting with 'Apply API:'\n\n";
    
    echo "========================\n";
    echo "Test complete!\n";
    echo "========================\n";
    
} catch (Exception $e) {
    echo "\n✗ Error: " . $e->getMessage() . "\n";
}
?>
