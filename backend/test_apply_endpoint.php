<?php
/**
 * Test Apply Endpoint
 * This script tests the job application endpoint directly
 */

header('Content-Type: text/plain');
echo "=== TEST APPLY ENDPOINT ===\n\n";

// Test data - modify these as needed
$testData = [
    'job_id' => 1,
    'proposed_bid' => 5000,
    'cover_letter' => 'I am interested in this job and have the required skills.'
];

echo "Test data:\n";
print_r($testData);
echo "\n";

// Make the request
$url = 'http://localhost/fundi/backend/api/fundi/apply.php';

echo "Sending POST request to: $url\n\n";

$ch = curl_init($url);
curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
curl_setopt($ch, CURLOPT_POST, true);
curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($testData));
curl_setopt($ch, CURLOPT_HTTPHEADER, [
    'Content-Type: application/json',
    'Accept: application/json'
]);
curl_setopt($ch, CURLOPT_TIMEOUT, 30);

$response = curl_exec($ch);
$httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
$error = curl_error($ch);
curl_close($ch);

echo "HTTP Status Code: $httpCode\n";
if ($error) {
    echo "cURL Error: $error\n";
}
echo "\nResponse:\n";
echo $response;
echo "\n\n";

// Parse JSON response
$decoded = json_decode($response, true);
if ($decoded) {
    echo "Parsed Response:\n";
    print_r($decoded);
} else {
    echo "Could not parse JSON response\n";
}

echo "\n=== TEST COMPLETE ===\n";
