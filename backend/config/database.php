<?php
/**
 * Database Configuration using PDO
 * Fundi Marketplace Backend
 */

// Disable HTML error display
ini_set('display_errors', 0);
ini_set('display_startup_errors', 0);

class Database {
    private $host = 'localhost';
    private $db_name = 'fundi';
    private $username = 'root';
    private $password = ''; // Default XAMPP has no password
    private $conn;
    
    // Singleton instance
    private static $instance = null;
    
    private function __construct() {
        $this->connect();
    }
    
    /**
     * Get singleton instance
     */
    public static function getInstance() {
        if (self::$instance === null) {
            self::$instance = new Database();
        }
        return self::$instance;
    }
    
    /**
     * Connect to database
     */
    private function connect() {
        try {
            $dsn = "mysql:host={$this->host};dbname={$this->db_name};charset=utf8mb4";
            $options = [
                PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                PDO::ATTR_EMULATE_PREPARES => false,
                PDO::ATTR_PERSISTENT => true
            ];
            
            $this->conn = new PDO($dsn, $this->username, $this->password, $options);
        } catch (PDOException $e) {
            $this->handleError("Connection failed: " . $e->getMessage());
        }
    }
    
    /**
     * Get connection
     */
    public function getConnection() {
        return $this->conn;
    }
    
    /**
     * Handle database errors
     */
    private function handleError($message) {
        error_log($message);
        http_response_code(500);
        header('Content-Type: application/json');
        echo json_encode([
            'success' => false,
            'message' => 'Database error occurred'
        ]);
        exit;
    }
    
    /**
     * Begin transaction
     */
    public function beginTransaction() {
        return $this->conn->beginTransaction();
    }
    
    /**
     * Commit transaction
     */
    public function commit() {
        return $this->conn->commit();
    }
    
    /**
     * Rollback transaction
     */
    public function rollBack() {
        return $this->conn->rollBack();
    }
    
    /**
     * Prepare statement
     */
    public function prepare($sql) {
        return $this->conn->prepare($sql);
    }
    
    /**
     * Execute query
     */
    public function query($sql) {
        return $this->conn->query($sql);
    }
    
    /**
     * Last insert ID
     */
    public function lastInsertId() {
        return $this->conn->lastInsertId();
    }
}

// Helper function to get database instance
function getDB() {
    return Database::getInstance();
}
