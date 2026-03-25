<?php
/**
 * Database Setup Script
 * Run this file to create and populate the database
 */

header('Content-Type: text/plain');
echo "Fundi Marketplace Database Setup\n";
echo "================================\n\n";

// Database configuration
$servername = "localhost";
$username = "root";
$password = "";
$dbname = "fundi";

try {
    // Connect without database first
    $conn = new mysqli($servername, $username, $password);
    
    if ($conn->connect_error) {
        die("Connection failed: " . $conn->connect_error);
    }
    
    echo "✓ Connected to MySQL server\n";
    
    // Drop database if exists
    $conn->query("DROP DATABASE IF EXISTS $dbname");
    echo "✓ Dropped existing database (if any)\n";
    
    // Create database
    $conn->query("CREATE DATABASE $dbname");
    echo "✓ Created database '$dbname'\n";
    
    // Select database
    $conn->select_db($dbname);
    echo "✓ Selected database\n\n";
    
    // Read and execute schema.sql
    $schema = file_get_contents(__DIR__ . '/schema.sql');
    if ($conn->multi_query($schema)) {
        echo "✓ Created database schema\n";
        // Clear any remaining results
        do {
            if ($result = $conn->store_result()) {
                $result->free();
            }
        } while ($conn->more_results() && $conn->next_result());
    } else {
        throw new Exception("Error creating schema: " . $conn->error);
    }
    
    // Read and execute sample_data.sql
    $sampleData = file_get_contents(__DIR__ . '/sample_data.sql');
    if ($conn->multi_query($sampleData)) {
        echo "✓ Inserted sample data\n";
        // Clear any remaining results
        do {
            if ($result = $conn->store_result()) {
                $result->free();
            }
        } while ($conn->more_results() && $conn->next_result());
    } else {
        throw new Exception("Error inserting sample data: " . $conn->error);
    }
    
    echo "\n================================\n";
    echo "✓ Database setup complete!\n";
    echo "================================\n\n";
    
    // Verify tables
    $result = $conn->query("SHOW TABLES");
    echo "Tables created:\n";
    while ($row = $result->fetch_row()) {
        echo "  - " . $row[0] . "\n";
    }
    
    echo "\nYou can now use the application!\n";
    
} catch (Exception $e) {
    echo "\n✗ Error: " . $e->getMessage() . "\n";
}

$conn->close();
?>
