<?php
/**
 * Command Line Test for Apply Endpoint
 * Usage: php backend/test_apply_cli.php
 */

// Test data
$testData = [
    'job_id' => 1,
    'proposed_bid' => 5000,
    'cover_letter' => 'I am interested in this job and have the required skills.'
];

echo "=== Testing Apply Endpoint ===\n";
echo "Test data: " . json_encode($testData) . "\n\n";

// Make request using file_get_contents
$url = 'http://localhost/fundi/backend/api/fundi/apply.php';

$options = [
    'http' => [
        'header'  => "Content-Type: application/json\r\n" .
                     "Accept: application/json\r\n",
        'method'  => 'POST',
        'content' => json_encode($testData),
        'timeout' => 30
    ]
];

$context  = stream_context_create($options);
$result = file_get_contents($url, false, $context);

if ($result === FALSE) {
    echo "ERROR: Failed to make request\n";
    echo "Check that:\n";
    echo "1. XAMPP Apache is running\n";
    echo "2. The URL is correct: $url\n";
    echo "3. You have internet connection\n";
} else {
    echo "Response:\n";
    echo $result . "\n\n";
    
    $decoded = json_decode($result, true);
    if ($decoded) {
        echo "Parsed response:\n";
        print_r($decoded);
    }
}

echo "\n=== Test Complete ===\n";
