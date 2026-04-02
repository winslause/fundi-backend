<?php
header('Content-Type: application/json');
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../config/helpers.php';

// Start session
session_start();

// Check if user is logged in
if (!isset($_SESSION['user_id'])) {
    echo json_encode([
        'success' => false,
        'message' => 'Unauthorized. Please login.'
    ]);
    exit;
}

$user_id = $_SESSION['user_id'];
$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'POST':
        // Update location
        updateLocation($user_id);
        break;
    case 'GET':
        // Get nearby users
        getNearbyUsers($user_id);
        break;
    default:
        echo json_encode([
            'success' => false,
            'message' => 'Invalid request method'
        ]);
}

/**
 * Update user's location
 */
function updateLocation($user_id) {
    $input = json_decode(file_get_contents('php://input'), true);
    
    $latitude = isset($input['latitude']) ? floatval($input['latitude']) : null;
    $longitude = isset($input['longitude']) ? floatval($input['longitude']) : null;
    
    if ($latitude === null || $longitude === null) {
        echo json_encode([
            'success' => false,
            'message' => 'Latitude and longitude are required'
        ]);
        return;
    }
    
    // Validate coordinates (Kenya roughly between -4.7 to 5 and 33.9 to 41.9)
    if ($latitude < -5 || $latitude > 6 || $longitude < 33 || $longitude > 42) {
        echo json_encode([
            'success' => false,
            'message' => 'Invalid coordinates'
        ]);
        return;
    }
    
    try {
        $db = getDB();
        
        // Update location in database
        $stmt = $db->prepare("UPDATE users SET latitude = ?, longitude = ?, updated_at = NOW() WHERE id = ?");
        $stmt->execute([$latitude, $longitude, $user_id]);
        
        echo json_encode([
            'success' => true,
            'message' => 'Location updated successfully',
            'data' => [
                'latitude' => $latitude,
                'longitude' => $longitude
            ]
        ]);
    } catch (PDOException $e) {
        error_log("Location update error: " . $e->getMessage());
        echo json_encode([
            'success' => false,
            'message' => 'Failed to update location'
        ]);
    }
}

/**
 * Get nearby users (fundis for clients, clients for fundis)
 */
function getNearbyUsers($user_id) {
    try {
        $db = getDB();
        
        // Get current user's role and location
        $stmt = $db->prepare("SELECT role, latitude, longitude FROM users WHERE id = ?");
        $stmt->execute([$user_id]);
        $user = $stmt->fetch();
        
        if (!$user || !$user['latitude'] || !$user['longitude']) {
            echo json_encode([
                'success' => false,
                'message' => 'Your location not set. Please enable location tracking.'
            ]);
            return;
        }
        
        $user_lat = floatval($user['latitude']);
        $user_lng = floatval($user['longitude']);
        $user_role = $user['role'];
        
        // Determine what role to search for
        $search_role = ($user_role === 'client') ? 'fundi' : 'client';
        
        // Get radius from query params (default 10km)
        $radius = isset($_GET['radius']) ? floatval($_GET['radius']) : 10;
        
        // Calculate approximate distance using Haversine formula
        // This is a simplified query - for production, use proper spatial queries
        $lat_delta = $radius / 111.0; // 1 degree latitude ≈ 111km
        $lng_delta = $radius / (111.0 * cos(deg2rad($user_lat)));
        
        // Get nearby users
        $query = "
            SELECT id, name, email, phone, profile_image, location, latitude, longitude,
                   role, title, bio, hourly_rate, is_available, is_verified, rating, review_count,
                   jobs_completed,
                   (6371 * acos(cos(radians(?)) * cos(radians(latitude)) * 
                    cos(radians(longitude) - radians(?)) + 
                    sin(radians(?)) * sin(radians(latitude)))) AS distance
            FROM users
            WHERE role = ?
              AND latitude BETWEEN ? AND ?
              AND longitude BETWEEN ? AND ?
              AND id != ?
              AND is_available = 1
            HAVING distance <= ?
            ORDER BY distance ASC
            LIMIT 50
        ";
        
        $stmt = $db->prepare($query);
        $min_lat = $user_lat - $lat_delta;
        $max_lat = $user_lat + $lat_delta;
        $min_lng = $user_lng - $lng_delta;
        $max_lng = $user_lng + $lng_delta;
        
        $stmt->execute([
            $user_lat, $user_lng, $user_lat,
            $search_role,
            $min_lat, $max_lat, $min_lng, $max_lng,
            $user_id,
            $radius
        ]);
        
        $nearby_users = [];
        while ($row = $stmt->fetch()) {
            $nearby_users[] = [
                'id' => $row['id'],
                'name' => $row['name'],
                'email' => $row['email'],
                'phone' => $row['phone'],
                'profile_image' => $row['profile_image'],
                'location' => $row['location'],
                'latitude' => floatval($row['latitude']),
                'longitude' => floatval($row['longitude']),
                'role' => $row['role'],
                'title' => $row['title'],
                'bio' => $row['bio'],
                'hourly_rate' => floatval($row['hourly_rate']),
                'is_available' => (bool)$row['is_available'],
                'is_verified' => (bool)$row['is_verified'],
                'rating' => floatval($row['rating']),
                'review_count' => intval($row['review_count']),
                'jobs_completed' => intval($row['jobs_completed']),
                'distance' => round($row['distance'], 2)
            ];
        }
        
        echo json_encode([
            'success' => true,
            'message' => 'Nearby users retrieved successfully',
            'data' => [
                'nearby_users' => $nearby_users,
                'your_location' => [
                    'latitude' => $user_lat,
                    'longitude' => $user_lng
                ]
            ]
        ]);
    } catch (PDOException $e) {
        error_log("Get nearby users error: " . $e->getMessage());
        echo json_encode([
            'success' => false,
            'message' => 'Failed to retrieve nearby users'
        ]);
    }
}
