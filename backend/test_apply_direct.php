<?php
/**
 * Direct Test Script for Job Application
 * This script tests the apply endpoint directly without Flutter
 */

header('Content-Type: text/html; charset=utf-8');
?>
<!DOCTYPE html>
<html>
<head>
    <title>Job Application Test</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .success { color: green; padding: 10px; background: #d4edda; border: 1px solid #c3e6cb; margin: 10px 0; }
        .error { color: red; padding: 10px; background: #f8d7da; border: 1px solid #f5c6cb; margin: 10px 0; }
        .info { color: blue; padding: 10px; background: #d1ecf1; border: 1px solid #bee5eb; margin: 10px 0; }
        .warning { color: orange; padding: 10px; background: #fff3cd; border: 1px solid #ffeaa7; margin: 10px 0; }
        pre { background: #f4f4f4; padding: 10px; overflow-x: auto; }
        form { margin: 20px 0; padding: 20px; background: #f9f9f9; border: 1px solid #ddd; }
        label { display: block; margin: 10px 0 5px; font-weight: bold; }
        input, textarea, select { width: 100%; padding: 8px; margin: 5px 0 15px; box-sizing: border-box; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; cursor: pointer; }
        button:hover { background: #0056b3; }
    </style>
</head>
<body>
    <h1>Job Application Test</h1>
    
    <?php
    require_once __DIR__ . '/config/database.php';
    require_once __DIR__ . '/config/helpers.php';
    
    // Start session
    if (session_status() === PHP_SESSION_NONE) {
        session_start();
    }
    
    echo '<div class="info">';
    echo '<strong>Session Info:</strong><br>';
    echo 'Session ID: ' . session_id() . '<br>';
    echo 'Session Status: ' . session_status() . '<br>';
    echo 'Logged In: ' . (isset($_SESSION['logged_in']) ? 'Yes' : 'No') . '<br>';
    if (isset($_SESSION['user_id'])) {
        echo 'User ID: ' . $_SESSION['user_id'] . '<br>';
        echo 'User Role: ' . ($_SESSION['user_role'] ?? 'Unknown') . '<br>';
    }
    echo '</div>';
    
    // Check if form submitted
    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        echo '<h2>Processing Application...</h2>';
        
        try {
            $db = getDB();
            
            // Get form data
            $jobId = intval($_POST['job_id'] ?? 0);
            $proposedBid = floatval($_POST['proposed_bid'] ?? 0);
            $coverLetter = $_POST['cover_letter'] ?? '';
            
            echo '<div class="info">';
            echo '<strong>Form Data:</strong><br>';
            echo 'Job ID: ' . $jobId . '<br>';
            echo 'Proposed Bid: ' . $proposedBid . '<br>';
            echo 'Cover Letter: ' . htmlspecialchars($coverLetter) . '<br>';
            echo '</div>';
            
            // Validate
            if (empty($jobId) || empty($proposedBid) || empty($coverLetter)) {
                echo '<div class="error">All fields are required!</div>';
            } else {
                // Check if job exists
                $stmt = $db->prepare("SELECT * FROM jobs WHERE id = ? AND status = 'open'");
                $stmt->execute([$jobId]);
                $job = $stmt->fetch();
                
                if (!$job) {
                    echo '<div class="error">Job not found or is no longer available!</div>';
                } else {
                    echo '<div class="success">Job found: ' . htmlspecialchars($job['title']) . '</div>';
                    
                    // Get a test fundi user
                    $fundiStmt = $db->query("SELECT id, name FROM users WHERE role = 'fundi' LIMIT 1");
                    $fundi = $fundiStmt->fetch();
                    
                    if (!$fundi) {
                        echo '<div class="error">No fundi users found in database!</div>';
                    } else {
                        echo '<div class="info">Using fundi: ' . htmlspecialchars($fundi['name']) . ' (ID: ' . $fundi['id'] . ')</div>';
                        
                        // Check if already applied
                        $stmt = $db->prepare("SELECT id FROM job_applications WHERE job_id = ? AND fundi_id = ?");
                        $stmt->execute([$jobId, $fundi['id']]);
                        if ($stmt->fetch()) {
                            echo '<div class="warning">Already applied for this job!</div>';
                        } else {
                            // Generate unique ID
                            $uniqueId = 'app_' . time() . '_' . bin2hex(random_bytes(4));
                            
                            echo '<div class="info">';
                            echo '<strong>Attempting INSERT:</strong><br>';
                            echo 'unique_id: ' . $uniqueId . '<br>';
                            echo 'job_id: ' . $jobId . '<br>';
                            echo 'fundi_id: ' . $fundi['id'] . '<br>';
                            echo 'proposed_bid: ' . $proposedBid . '<br>';
                            echo '</div>';
                            
                            // BEGIN TRANSACTION
                            echo '<div class="info">Beginning transaction...</div>';
                            $db->beginTransaction();
                            
                            try {
                                $stmt = $db->prepare("
                                    INSERT INTO job_applications (unique_id, job_id, fundi_id, proposed_bid, cover_letter, status)
                                    VALUES (?, ?, ?, ?, ?, 'pending')
                                ");
                                
                                $result = $stmt->execute([$uniqueId, $jobId, $fundi['id'], $proposedBid, $coverLetter]);
                                
                                if ($result) {
                                    $applicationId = $db->lastInsertId();
                                    echo '<div class="success">INSERT successful! Application ID: ' . $applicationId . '</div>';
                                    
                                    // Verify
                                    $verifyStmt = $db->prepare("SELECT * FROM job_applications WHERE id = ?");
                                    $verifyStmt->execute([$applicationId]);
                                    $record = $verifyStmt->fetch();
                                    
                                    if ($record) {
                                        echo '<div class="success">Record verified in database!</div>';
                                        echo '<pre>' . print_r($record, true) . '</pre>';
                                    } else {
                                        echo '<div class="error">Record NOT found after INSERT!</div>';
                                    }
                                    
                                    // Update job count
                                    $stmt = $db->prepare("UPDATE jobs SET applications_count = applications_count + 1 WHERE id = ?");
                                    $stmt->execute([$jobId]);
                                    echo '<div class="success">Updated job applications count</div>';
                                    
                                    // COMMIT
                                    echo '<div class="info">Committing transaction...</div>';
                                    $db->commit();
                                    echo '<div class="success">Transaction committed successfully!</div>';
                                    
                                } else {
                                    echo '<div class="error">INSERT failed!</div>';
                                    echo '<pre>Error: ' . print_r($stmt->errorInfo(), true) . '</pre>';
                                    echo '<div class="info">Rolling back transaction...</div>';
                                    $db->rollBack();
                                }
                                
                            } catch (Exception $e) {
                                echo '<div class="error">Exception during INSERT: ' . $e->getMessage() . '</div>';
                                echo '<div class="info">Rolling back transaction...</div>';
                                $db->rollBack();
                            }
                        }
                    }
                }
            }
            
        } catch (Exception $e) {
            echo '<div class="error">Error: ' . $e->getMessage() . '</div>';
            echo '<pre>' . $e->getTraceAsString() . '</pre>';
        }
    }
    
    // Show form
    echo '<h2>Test Application Form</h2>';
    
    // Get available jobs
    try {
        $db = getDB();
        $jobsStmt = $db->query("SELECT id, title, status FROM jobs WHERE status = 'open' LIMIT 10");
        $jobs = $jobsStmt->fetchAll();
        
        if (count($jobs) === 0) {
            echo '<div class="warning">No open jobs found. Please create a job first.</div>';
        } else {
            echo '<form method="POST">';
            echo '<label for="job_id">Select Job:</label>';
            echo '<select name="job_id" id="job_id" required>';
            echo '<option value="">-- Select a job --</option>';
            foreach ($jobs as $job) {
                echo '<option value="' . $job['id'] . '">' . htmlspecialchars($job['title']) . ' (ID: ' . $job['id'] . ')</option>';
            }
            echo '</select>';
            
            echo '<label for="proposed_bid">Proposed Bid (KSh):</label>';
            echo '<input type="number" name="proposed_bid" id="proposed_bid" step="0.01" min="0" required value="1000">';
            
            echo '<label for="cover_letter">Cover Letter:</label>';
            echo '<textarea name="cover_letter" id="cover_letter" rows="5" required>This is a test application from the debug script.</textarea>';
            
            echo '<button type="submit">Submit Test Application</button>';
            echo '</form>';
        }
    } catch (Exception $e) {
        echo '<div class="error">Error loading jobs: ' . $e->getMessage() . '</div>';
    }
    
    // Show current records
    echo '<h2>Current Job Applications</h2>';
    try {
        $db = getDB();
        $countStmt = $db->query("SELECT COUNT(*) as count FROM job_applications");
        $count = $countStmt->fetch()['count'];
        echo '<div class="info">Total records in job_applications table: ' . $count . '</div>';
        
        if ($count > 0) {
            $recordsStmt = $db->query("SELECT * FROM job_applications ORDER BY id DESC LIMIT 10");
            $records = $recordsStmt->fetchAll();
            echo '<table border="1" cellpadding="5" cellspacing="0" style="border-collapse: collapse; width: 100%;">';
            echo '<tr><th>ID</th><th>Unique ID</th><th>Job ID</th><th>Fundi ID</th><th>Proposed Bid</th><th>Status</th><th>Applied At</th></tr>';
            foreach ($records as $rec) {
                echo '<tr>';
                echo '<td>' . $rec['id'] . '</td>';
                echo '<td>' . $rec['unique_id'] . '</td>';
                echo '<td>' . $rec['job_id'] . '</td>';
                echo '<td>' . $rec['fundi_id'] . '</td>';
                echo '<td>' . $rec['proposed_bid'] . '</td>';
                echo '<td>' . $rec['status'] . '</td>';
                echo '<td>' . $rec['applied_at'] . '</td>';
                echo '</tr>';
            }
            echo '</table>';
        }
    } catch (Exception $e) {
        echo '<div class="error">Error loading applications: ' . $e->getMessage() . '</div>';
    }
    ?>
    
    <hr>
    <h2>Quick Links</h2>
    <ul>
        <li><a href="debug_job_application.php">Run Full Debug Script</a></li>
        <li><a href="test_apply_endpoint.php">Test Endpoint Accessibility</a></li>
        <li><a href="api/fundi/apply.php">Test Apply Endpoint (GET)</a></li>
    </ul>
</body>
</html>
