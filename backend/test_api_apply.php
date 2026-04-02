<?php
/**
 * Test API Apply Endpoint Directly
 * Run this to test the apply API endpoint from the browser
 */

header('Content-Type: text/plain');
echo "API Apply Endpoint Test\n";
echo "=======================\n\n";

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
        echo "   ✗ No open jobs found\n";
        exit;
    }
    $job = $jobResult->fetch_assoc();
    echo "   ✓ Found job: ID={$job['id']}, Title={$job['title']}\n\n";
    
    // Get a test fundi
    echo "2. Getting a test fundi...\n";
    $fundiResult = $conn->query("SELECT id, name, email FROM users WHERE role = 'fundi' LIMIT 1");
    if ($fundiResult->num_rows === 0) {
        echo "   ✗ No fundis found\n";
        exit;
    }
    $fundi = $fundiResult->fetch_assoc();
    echo "   ✓ Found fundi: ID={$fundi['id']}, Name={$fundi['name']}\n\n";
    
    // Test the API endpoint
    echo "3. Testing API endpoint...\n";
    echo "   To test the API endpoint, you need to:\n\n";
    
    echo "   Option A: Test from Flutter app\n";
    echo "   --------------------------------\n";
    echo "   1. Log in as fundi: {$fundi['email']}\n";
    echo "   2. Apply for job: {$job['title']}\n";
    echo "   3. Check PHP error log for debug messages\n\n";
    
    echo "   Option B: Test with cURL (if you have it)\n";
    echo "   ------------------------------------------\n";
    echo "   curl -X POST http://localhost/fundi/backend/api/fundi/apply.php \\\n";
    echo "     -H \"Content-Type: application/json\" \\\n";
    echo "     -H \"Cookie: PHPSESSID=YOUR_SESSION_ID\" \\\n";
    echo "     -d '{\"job_id\": {$job['id']}, \"proposed_bid\": 1500, \"cover_letter\": \"Test cover letter\"}'\n\n";
    
    echo "   Option C: Test with browser extension (Postman/REST Client)\n";
    echo "   ------------------------------------------------------------\n";
    echo "   URL: http://localhost/fundi/backend/api/fundi/apply.php\n";
    echo "   Method: POST\n";
    echo "   Headers:\n";
    echo "     Content-Type: application/json\n";
    echo "     Cookie: PHPSESSID=YOUR_SESSION_ID\n";
    echo "   Body:\n";
    echo "     {\"job_id\": {$job['id']}, \"proposed_bid\": 1500, \"cover_letter\": \"Test cover letter\"}\n\n";
    
    echo "4. Checking PHP error log...\n";
    $errorLog = ini_get('error_log');
    if ($errorLog && file_exists($errorLog)) {
        echo "   ✓ Error log found: $errorLog\n";
        echo "   Check this file for debug messages starting with 'Apply API:'\n\n";
    } else {
        echo "   ⚠ Error log not found at: $errorLog\n";
        echo "   Run check_error_log.php to find the error log location\n\n";
    }
    
    echo "5. What to look for in error log:\n";
    echo "   - 'Apply API: ====== NEW REQUEST ======'\n";
    echo "   - 'Apply API: Method: POST'\n";
    echo "   - 'Apply API: Session ID: ...'\n";
    echo "   - 'Apply API: Session data: ...'\n";
    echo "   - 'Apply API: User authenticated - ID: ...'\n";
    echo "   - 'Apply API: Database connection successful'\n";
    echo "   - 'Apply API: Received input: ...'\n";
    echo "   - 'Apply API: Creating application with unique_id: ...'\n";
    echo "   - 'Apply API: Application created with ID: ...'\n\n";
    
    echo "6. If you see 'Authentication required' error:\n";
    echo "   - Session is not being maintained\n";
    echo "   - Check that Flutter app is sending session cookie\n";
    echo "   - Verify _sessionCookie in ApiService is not null\n\n";
    
    echo "=======================\n";
    echo "Test complete!\n";
    echo "=======================\n";
    
} catch (Exception $e) {
    echo "\n✗ Error: " . $e->getMessage() . "\n";
}
?>
