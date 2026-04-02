<?php
/**
 * Fix Job Attachments - Store as proper JSON array
 * Run this via browser: http://10.194.72.116/fundi/backend/fix_job_images.php
 */

require_once __DIR__ . '/config/database.php';

// Get PDO directly
$db = Database::getInstance()->getConnection();

echo "Fixing job image attachments...\n";

// Update job_1 with 3 images - proper JSON format
$db->exec("UPDATE jobs SET attachments = '[\"https://images.unsplash.com/photo-1585704032915-c3400ca199e7?w=400\",\"https://images.unsplash.com/photo-1556909114-f6e7ad7d3136?w=400\",\"https://images.unsplash.com/photo-1552321554-5fefe8c9ef14?w=400\"]' WHERE unique_id = 'job_1'");

// Update job_2 with 3 images
$db->exec("UPDATE jobs SET attachments = '[\"https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=400\",\"https://images.unsplash.com/photo-1497366216548-37526070297c?w=400\",\"https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=400\"]' WHERE unique_id = 'job_2'");

// Update job_3 with 3 images
$db->exec("UPDATE jobs SET attachments = '[\"https://images.unsplash.com/photo-1556909114-44e3e70034e2?w=400\",\"https://images.unsplash.com/photo-1577140917170-285929fb55b7?w=400\",\"https://images.unsplash.com/photo-1611269154421-4e27233ac5c7?w=400\"]' WHERE unique_id = 'job_3'");

// Update job_4 with 3 images
$db->exec("UPDATE jobs SET attachments = '[\"https://images.unsplash.com/photo-1556909172-54557c7e4fb7?w=400\",\"https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?w=400\",\"https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=400\"]' WHERE unique_id = 'job_4'");

// Update job_5 with 3 images
$db->exec("UPDATE jobs SET attachments = '[\"https://images.unsplash.com/photo-1562259949-e8e7689d7828?w=400\",\"https://images.unsplash.com/photo-1579783902614-a3fb3927b6a5?w=400\",\"https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=400\"]' WHERE unique_id = 'job_5'");

// Update job_6 with 3 images
$db->exec("UPDATE jobs SET attachments = '[\"https://images.unsplash.com/photo-1504307651254-35680f356dfd?w=400\",\"https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=400\",\"https://images.unsplash.com/photo-1533090368676-1fd25485db88?w=400\"]' WHERE unique_id = 'job_6'");

// Update job_7 with 3 images
$db->exec("UPDATE jobs SET attachments = '[\"https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=400\",\"https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=400\",\"https://images.unsplash.com/photo-1497366216548-37526070297c?w=400\"]' WHERE unique_id = 'job_7'");

// Update job_8 with 3 images
$db->exec("UPDATE jobs SET attachments = '[\"https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=400\",\"https://images.unsplash.com/photo-1518780664697-55e3ad937233?w=400\",\"https://images.unsplash.com/photo-1632778149955-e80f8ceca2e8?w=400\"]' WHERE unique_id = 'job_8'");

// Verify the updates
$stmt = $db->query("SELECT id, unique_id, title, attachments FROM jobs WHERE status = 'open'");
$jobs = $stmt->fetchAll(PDO::FETCH_ASSOC);

echo "Jobs updated successfully!\n\n";
foreach ($jobs as $job) {
    echo "Job: " . $job['title'] . "\n";
    $atts = json_decode($job['attachments'] ?? '[]', true);
    echo "Attachments count: " . count($atts) . "\n";
    foreach ($atts as $att) {
        echo "  - $att\n";
    }
    echo "\n";
}