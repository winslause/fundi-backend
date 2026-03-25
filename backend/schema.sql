-- Database Schema for Fundi Marketplace
-- Database: fundi

-- Create database if not exists
CREATE DATABASE IF NOT EXISTS fundi;
USE fundi;

-- Users table (base table for all user types)
CREATE TABLE IF NOT EXISTS users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    unique_id VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    phone VARCHAR(20) NOT NULL,
    password VARCHAR(255) NOT NULL,
    role ENUM('client', 'fundi', 'admin') NOT NULL DEFAULT 'client',
    profile_image VARCHAR(255),
    location VARCHAR(255),
    latitude DECIMAL(10,8) DEFAULT NULL,
    longitude DECIMAL(11,8) DEFAULT NULL,
    bio TEXT,
    title VARCHAR(100),
    hourly_rate DECIMAL(10,2) DEFAULT 0,
    is_available BOOLEAN DEFAULT TRUE,
    is_verified BOOLEAN DEFAULT FALSE,
    is_featured BOOLEAN DEFAULT FALSE,
    rating DECIMAL(3,2) DEFAULT 0,
    review_count INT DEFAULT 0,
    jobs_completed INT DEFAULT 0,
    earnings DECIMAL(12,2) DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_email (email),
    INDEX idx_role (role),
    INDEX idx_unique_id (unique_id)
);

-- Fundi specific skills (many-to-many)
CREATE TABLE IF NOT EXISTS fundi_skills (
    id INT AUTO_INCREMENT PRIMARY KEY,
    fundi_id INT NOT NULL,
    skill VARCHAR(100) NOT NULL,
    FOREIGN KEY (fundi_id) REFERENCES users(id) ON DELETE CASCADE,
    UNIQUE KEY unique_skill (fundi_id, skill)
);

-- Fundi certifications (many-to-many)
CREATE TABLE IF NOT EXISTS fundi_certifications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    fundi_id INT NOT NULL,
    certification VARCHAR(255) NOT NULL,
    FOREIGN KEY (fundi_id) REFERENCES users(id) ON DELETE CASCADE,
    UNIQUE KEY unique_cert (fundi_id, certification)
);

-- Fundi languages (many-to-many)
CREATE TABLE IF NOT EXISTS fundi_languages (
    id INT AUTO_INCREMENT PRIMARY KEY,
    fundi_id INT NOT NULL,
    language VARCHAR(50) NOT NULL,
    FOREIGN KEY (fundi_id) REFERENCES users(id) ON DELETE CASCADE,
    UNIQUE KEY unique_lang (fundi_id, language)
);

-- Portfolio items for fundis
CREATE TABLE IF NOT EXISTS portfolio_items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    fundi_id INT NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    image_url VARCHAR(255),
    completed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (fundi_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_fundi_id (fundi_id)
);

-- Categories for jobs
CREATE TABLE IF NOT EXISTS categories (
    id INT AUTO_INCREMENT PRIMARY KEY,
    unique_id VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    icon VARCHAR(50),
    color VARCHAR(20),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_name (name)
);

-- Jobs table
CREATE TABLE IF NOT EXISTS jobs (
    id INT AUTO_INCREMENT PRIMARY KEY,
    unique_id VARCHAR(50) UNIQUE NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    category_id INT NOT NULL,
    client_id INT NOT NULL,
    assigned_fundi_id INT,
    budget DECIMAL(10,2) NOT NULL,
    location VARCHAR(255) NOT NULL,
    required_skills TEXT,
    attachments TEXT,
    status ENUM('open', 'in_progress', 'completed', 'cancelled') DEFAULT 'open',
    is_featured BOOLEAN DEFAULT FALSE,
    applications_count INT DEFAULT 0,
    posted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    deadline TIMESTAMP NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (category_id) REFERENCES categories(id),
    FOREIGN KEY (client_id) REFERENCES users(id),
    FOREIGN KEY (assigned_fundi_id) REFERENCES users(id),
    INDEX idx_category (category_id),
    INDEX idx_client (client_id),
    INDEX idx_status (status)
);

-- Job applications
CREATE TABLE IF NOT EXISTS job_applications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    unique_id VARCHAR(50) UNIQUE NOT NULL,
    job_id INT NOT NULL,
    fundi_id INT NOT NULL,
    proposed_bid DECIMAL(10,2) NOT NULL,
    cover_letter TEXT,
    status ENUM('pending', 'accepted', 'rejected', 'withdrawn') DEFAULT 'pending',
    applied_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    responded_at TIMESTAMP NULL,
    client_feedback TEXT,
    FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE CASCADE,
    FOREIGN KEY (fundi_id) REFERENCES users(id),
    UNIQUE KEY unique_application (job_id, fundi_id),
    INDEX idx_job (job_id),
    INDEX idx_fundi (fundi_id)
);

-- Reviews
CREATE TABLE IF NOT EXISTS reviews (
    id INT AUTO_INCREMENT PRIMARY KEY,
    unique_id VARCHAR(50) UNIQUE NOT NULL,
    job_id INT NOT NULL,
    from_user_id INT NOT NULL,
    to_user_id INT NOT NULL,
    rating DECIMAL(2,1) NOT NULL,
    comment TEXT,
    images TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (job_id) REFERENCES jobs(id),
    FOREIGN KEY (from_user_id) REFERENCES users(id),
    FOREIGN KEY (to_user_id) REFERENCES users(id),
    INDEX idx_from_user (from_user_id),
    INDEX idx_to_user (to_user_id)
);

-- Messages
CREATE TABLE IF NOT EXISTS messages (
    id INT AUTO_INCREMENT PRIMARY KEY,
    unique_id VARCHAR(50) UNIQUE NOT NULL,
    sender_id INT NOT NULL,
    receiver_id INT NOT NULL,
    content TEXT NOT NULL,
    job_id INT,
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (sender_id) REFERENCES users(id),
    FOREIGN KEY (receiver_id) REFERENCES users(id),
    FOREIGN KEY (job_id) REFERENCES jobs(id),
    INDEX idx_sender (sender_id),
    INDEX idx_receiver (receiver_id)
);

-- Notifications
CREATE TABLE IF NOT EXISTS notifications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    unique_id VARCHAR(50) UNIQUE NOT NULL,
    user_id INT NOT NULL,
    title VARCHAR(255) NOT NULL,
    body TEXT NOT NULL,
    action_id VARCHAR(50),
    action_type VARCHAR(50),
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_user (user_id),
    INDEX idx_created (created_at)
);

-- Client specific fields
CREATE TABLE IF NOT EXISTS clients (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL UNIQUE,
    jobs_posted INT DEFAULT 0,
    total_spent DECIMAL(12,2) DEFAULT 0,
    preferred_fundis TEXT,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- Insert default categories
INSERT INTO categories (unique_id, name, icon, color, is_active) VALUES
('cat_1', 'Plumbing', '🚰', '#1976D2', TRUE),
('cat_2', 'Electrical', '⚡', '#FFA000', TRUE),
('cat_3', 'Carpentry', '🪚', '#795548', TRUE),
('cat_4', 'Masonry', '🧱', '#616161', TRUE),
('cat_5', 'Painting', '🎨', '#7B1FA2', TRUE),
('cat_6', 'Welding', '🔥', '#D32F2F', TRUE),
('cat_7', 'Roofing', '🏠', '#E65100', TRUE),
('cat_8', 'Landscaping', '🌳', '#388E3C', TRUE);

-- Sample admin user (password: admin123)
INSERT INTO users (unique_id, name, email, phone, password, role, is_verified) VALUES
('admin_1', 'John Mwangi', 'admin@fundimarketplace.com', '+254 700 000001', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'admin', TRUE);

-- Password reset tokens table
CREATE TABLE IF NOT EXISTS password_reset_tokens (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    token VARCHAR(255) NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    used_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_token (token),
    INDEX idx_user (user_id)
);

-- User online status tracking
CREATE TABLE IF NOT EXISTS user_sessions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL UNIQUE,
    is_online BOOLEAN DEFAULT FALSE,
    last_seen TIMESTAMP NULL,
    socket_id VARCHAR(255),
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_user (user_id),
    INDEX idx_online (is_online)
);

-- Quotations for accepted jobs
CREATE TABLE IF NOT EXISTS quotations (
    id INT AUTO_INCREMENT PRIMARY KEY,
    unique_id VARCHAR(50) UNIQUE NOT NULL,
    job_id INT NOT NULL,
    fundi_id INT NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    description TEXT,
    status ENUM('pending', 'accepted', 'rejected') DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    responded_at TIMESTAMP NULL,
    FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE CASCADE,
    FOREIGN KEY (fundi_id) REFERENCES users(id),
    INDEX idx_job (job_id),
    INDEX idx_fundi (fundi_id)
);

-- Skills master table (all available skills)
CREATE TABLE IF NOT EXISTS skills (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    category VARCHAR(50),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_name (name),
    INDEX idx_category (category)
);

-- Insert default skills
INSERT INTO skills (name, category) VALUES
('Plumbing', 'Technical'),
('Electrical Wiring', 'Technical'),
('Carpentry', 'Technical'),
('Masonry', 'Technical'),
('Painting', 'Technical'),
('Welding', 'Technical'),
('Roofing', 'Technical'),
('Landscaping', 'Technical'),
('Appliance Repair', 'Technical'),
('Air Conditioning', 'Technical'),
('Tiling', 'Technical'),
('Flooring', 'Technical'),
('Glass Repair', 'Technical'),
('Pest Control', 'Service'),
('Cleaning', 'Service'),
('Moving', 'Service'),
('Assembly', 'Service');
