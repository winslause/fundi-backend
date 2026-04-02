<?php
/**
 * Check PHP Error Log Configuration
 * Run this to find where PHP errors are being logged
 */

header('Content-Type: text/plain');
echo "PHP Error Log Configuration Check\n";
echo "==================================\n\n";

// Check error log settings
echo "1. PHP Error Log Settings:\n";
echo "   error_log: " . ini_get('error_log') . "\n";
echo "   log_errors: " . ini_get('log_errors') . "\n";
echo "   display_errors: " . ini_get('display_errors') . "\n";
echo "   error_reporting: " . ini_get('error_reporting') . "\n\n";

// Check common error log locations
echo "2. Checking common error log locations:\n";
$logLocations = [
    'C:\\xampp\\php\\logs\\php_error_log',
    'C:\\xampp\\apache\\logs\\error.log',
    'C:\\xampp\\logs\\php_error_log',
    '/var/log/php/error.log',
    '/var/log/apache2/error.log',
];

foreach ($logLocations as $location) {
    if (file_exists($location)) {
        echo "   ✓ Found: $location\n";
        echo "   Size: " . filesize($location) . " bytes\n";
        echo "   Last modified: " . date('Y-m-d H:i:s', filemtime($location)) . "\n";
        
        // Show last 10 lines
        echo "\n   Last 10 lines:\n";
        $lines = file($location);
        $lastLines = array_slice($lines, -10);
        foreach ($lastLines as $line) {
            echo "   " . $line;
        }
        echo "\n";
    } else {
        echo "   ✗ Not found: $location\n";
    }
}

// Test error logging
echo "\n3. Testing error logging...\n";
error_log("Test error message from check_error_log.php - " . date('Y-m-d H:i:s'));
echo "   ✓ Test error message sent\n";
echo "   Check the error log to see if it was recorded\n\n";

// Check if we can write to the error log
echo "4. Checking write permissions...\n";
$errorLog = ini_get('error_log');
if ($errorLog) {
    if (is_writable($errorLog)) {
        echo "   ✓ Error log is writable: $errorLog\n";
    } else {
        echo "   ✗ Error log is NOT writable: $errorLog\n";
    }
} else {
    echo "   ⚠ error_log is not set in php.ini\n";
    echo "   Errors may be going to the web server error log instead\n";
}

echo "\n==================================\n";
echo "Check complete!\n";
echo "==================================\n";
?>
