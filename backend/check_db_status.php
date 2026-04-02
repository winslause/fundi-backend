<?php
/**
 * Quick Database Status Check
 * Run this from command line: php backend/check_db_status.php
 */

echo "=== DATABASE STATUS CHECK ===\n\n";

try {
    require_once __DIR__ . '/config/database.php';
    $db = getDB();
    
    echo "✓ Database connection successful\n\n";
    
    // Check job_applications table
    echo "1. job_applications table:\n";
    $result = $db->query("SELECT COUNT(*) as count FROM job_applications");
    $count = $result->fetch()['count'];
    echo "   Records: $count\n";
    
    if ($count > 0) {
        $result = $db->query("SELECT * FROM job_applications ORDER BY id DESC LIMIT 3");
        $records = $result->fetchAll();
        echo "   Recent records:\n";
        foreach ($records as $rec) {
            echo "   - ID: {$rec['id']}, job_id: {$rec['job_id']}, fundi_id: {$rec['fundi_id']}, status: {$rec['status']}\n";
        }
    }
    echo "\n";
    
    // Check jobs table
    echo "2. jobs table:\n";
    $result = $db->query("SELECT COUNT(*) as count FROM jobs");
    $count = $result->fetch()['count'];
    echo "   Total jobs: $count\n";
    
    $result = $db->query("SELECT COUNT(*) as count FROM jobs WHERE status = 'open'");
    $openCount = $result->fetch()['count'];
    echo "   Open jobs: $openCount\n\n";
    
    // Check users table
    echo "3. users table:\n";
    $result = $db->query("SELECT COUNT(*) as count FROM users");
    $count = $result->fetch()['count'];
    echo "   Total users: $count\n";
    
    $result = $db->query("SELECT COUNT(*) as count FROM users WHERE role = 'fundi'");
    $fundiCount = $result->fetch()['count'];
    echo "   Fundi users: $fundiCount\n";
    
    $result = $db->query("SELECT COUNT(*) as count FROM users WHERE role = 'client'");
    $clientCount = $result->fetch()['count'];
    echo "   Client users: $clientCount\n\n";
    
    // Check notifications table
    echo "4. notifications table:\n";
    $result = $db->query("SELECT COUNT(*) as count FROM notifications");
    $count = $result->fetch()['count'];
    echo "   Records: $count\n\n";
    
    // Check for recent activity
    echo "5. Recent activity (last 24 hours):\n";
    $result = $db->query("SELECT COUNT(*) as count FROM job_applications WHERE applied_at >= DATE_SUB(NOW(), INTERVAL 24 HOUR)");
    $recentApps = $result->fetch()['count'];
    echo "   Applications: $recentApps\n";
    
    $result = $db->query("SELECT COUNT(*) as count FROM notifications WHERE created_at >= DATE_SUB(NOW(), INTERVAL 24 HOUR)");
    $recentNotifs = $result->fetch()['count'];
    echo "   Notifications: $recentNotifs\n\n";
    
    echo "=== CHECK COMPLETE ===\n";
    
} catch (Exception $e) {
    echo "✗ Error: " . $e->getMessage() . "\n";
    exit(1);
}
?>
