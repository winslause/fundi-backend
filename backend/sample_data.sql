-- Sample Data for Fundi Marketplace
-- Run this after schema.sql

USE fundi;

-- Insert sample clients
INSERT INTO users (unique_id, name, email, phone, password, role, profile_image, location, is_verified) VALUES
('client_1', 'Sarah Johnson', 'sarah.johnson@email.com', '+254 700 111111', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'client', 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150', 'Nairobi, Kenya', TRUE),
('client_2', 'Michael Chen', 'michael.chen@email.com', '+254 700 222222', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'client', 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150', 'Mombasa, Kenya', TRUE),
('client_3', 'Emily Wambui', 'emily.wambui@email.com', '+254 700 333333', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'client', 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=150', 'Kisumu, Kenya', TRUE);

-- Insert sample fundis
INSERT INTO users (unique_id, name, email, phone, password, role, profile_image, location, bio, title, hourly_rate, is_available, is_verified, is_featured, rating, review_count, jobs_completed, earnings) VALUES
('fundi_1', 'Joseph Kamau', 'joseph.kamau@email.com', '+254 700 444444', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'fundi', 'https://images.unsplash.com/photo-1560250097-0b93528c311a?w=150', 'Nairobi, Kenya', 'Expert plumber with over 10 years of experience in residential and commercial plumbing. Specialized in pipe fitting, leak repairs, and bathroom renovations.', 'Master Plumber', 1500.00, TRUE, TRUE, TRUE, 4.8, 45, 120, 180000.00),
('fundi_2', 'David Ochieng', 'david.ochieng@email.com', '+254 700 555555', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'fundi', 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e?w=150', 'Kisumu, Kenya', 'Licensed electrician specializing in residential and commercial electrical installations. Expert in wiring, panel upgrades, and electrical repairs.', 'Certified Electrician', 2000.00, TRUE, TRUE, TRUE, 4.9, 62, 145, 290000.00),
('fundi_3', 'James Mwiti', 'james.mwiti@email.com', '+254 700 666666', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'fundi', 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150', 'Nairobi, Kenya', 'Professional carpenter with expertise in furniture making, cabinetry, and wood repairs. Creating beautiful pieces for homes and offices.', 'Professional Carpenter', 1800.00, TRUE, TRUE, FALSE, 4.7, 38, 89, 160200.00),
('fundi_4', 'Robert Otieno', 'robert.otieno@email.com', '+254 700 777777', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'fundi', 'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?w=150', 'Mombasa, Kenya', 'Experienced mason specializing in brick laying, concrete work, and stone masonry. Quality construction services for all building needs.', 'Expert Mason', 1600.00, TRUE, TRUE, FALSE, 4.6, 28, 67, 107200.00),
('fundi_5', 'Peter Njoroge', 'peter.njoroge@email.com', '+254 700 888888', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'fundi', 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=150', 'Nairobi, Kenya', 'Skilled painter with an eye for detail. Specializing in interior and exterior painting, decorative finishes, and color consulting.', 'Professional Painter', 1200.00, TRUE, TRUE, TRUE, 4.8, 51, 98, 117600.00),
('fundi_6', 'Francis Maina', 'francis.maina@email.com', '+254 700 999999', '$2y$10$i5hYKL7FuDFFEbpNrhcnmOvD2.euqfSM/4IBJeDcJDFbbbJz7U1nW', 'fundi', 'https://images.unsplash.com/photo-1566492031773-4f4e44671857?w=150', 'Nakuru, Kenya', 'Welder and metal fabricator with expertise in structural welding, custom metalwork, and repair services.', 'Certified Welder', 2200.00, TRUE, TRUE, FALSE, 4.5, 22, 54, 118800.00);

-- Insert fundi skills
INSERT INTO fundi_skills (fundi_id, skill) VALUES
(2, 'Pipe Fitting'), (2, 'Leak Repair'), (2, 'Bathroom Renovation'), (2, 'Water Heater Installation'),
(3, 'Wiring'), (3, 'Panel Upgrades'), (3, 'Electrical Repairs'), (3, 'Lighting Installation'),
(4, 'Furniture Making'), (4, 'Cabinetry'), (4, 'Wood Repair'), (4, 'Custom Carpentry'),
(5, 'Brick Laying'), (5, 'Concrete Work'), (5, 'Stone Masonry'), (5, 'Foundation Work'),
(6, 'Interior Painting'), (6, 'Exterior Painting'), (6, 'Decorative Finishes'), (6, 'Color Consulting'),
(7, 'Structural Welding'), (7, 'Metal Fabrication'), (7, 'Pipe Welding'), (7, 'Repair Services');

-- Insert fundi certifications
INSERT INTO fundi_certifications (fundi_id, certification) VALUES
(2, 'Kenya Plumbing Certificate'),
(2, 'ISO 9001 Certified'),
(3, 'Kenya Electrical Contractor License'),
(3, 'Safety Certification'),
(4, 'Carpentry Master Certificate'),
(5, 'Masonry Certification'),
(6, 'Professional Painter Certification'),
(7, 'Welder Certification');

-- Insert fundi languages
INSERT INTO fundi_languages (fundi_id, language) VALUES
(2, 'English'), (2, 'Swahili'), (2, 'Kikuyu'),
(3, 'English'), (3, 'Swahili'), (3, 'Luo'),
(4, 'English'), (4, 'Swahili'), (4, 'Kikuyu'),
(5, 'English'), (5, 'Swahili'), (5, 'Luo'),
(6, 'English'), (6, 'Swahili'), (6, 'Kikuyu'),
(7, 'English'), (7, 'Swahili'), (7, 'Kalenjin');

-- Insert portfolio items for fundis
INSERT INTO portfolio_items (fundi_id, title, description, image_url) VALUES
(2, 'Modern Bathroom Renovation', 'Complete bathroom remodel with modern fixtures', 'https://images.unsplash.com/photo-1552321554-5fefe8c9ef14?w=400'),
(2, 'Kitchen Plumbing Upgrade', 'Full kitchen plumbing system installation', 'https://images.unsplash.com/photo-1556909114-f6e7ad7d3136?w=400'),
(3, 'Commercial Building Wiring', 'Complete electrical wiring for office building', 'https://images.unsplash.com/photo-1497366216548-37526070297c?w=400'),
(3, 'Home Electrical Panel', 'Electrical panel upgrade for residential home', 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=400'),
(4, 'Custom Oak Cabinet', 'Handmade oak cabinets for modern kitchen', 'https://images.unsplash.com/photo-1556909114-44e3e70034e2?w=400'),
(4, 'Wooden Dining Table', 'Custom dining table for restaurant', 'https://images.unsplash.com/photo-1577140917170-285929fb55b7?w=400'),
(5, 'Interior Wall Painting', 'Professional interior painting for villa', 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?w=400'),
(6, 'Metal Gate Fabrication', 'Custom metal gate for residential compound', 'https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=400');

-- Insert sample jobs
INSERT INTO jobs (unique_id, title, description, category_id, client_id, budget, location, required_skills, attachments, status, is_featured, applications_count) VALUES
('job_1', 'Fix Leaking Kitchen Sink', 'Our kitchen sink is leaking and needs immediate repair. Looking for an experienced plumber to fix the pipes and prevent water damage.', 1, 1, 5000.00, 'Nairobi, Kilimani', '["Pipe Repair", "Leak Detection", "Plumbing"]', '["https://images.unsplash.com/photo-1585704032915-c3400ca199e7?w=400","https://images.unsplash.com/photo-1556909114-f6e7ad7d3136?w=400","https://images.unsplash.com/photo-1552321554-5fefe8c9ef14?w=400"]', 'open', TRUE, 3),
('job_2', 'Install New Electrical Wiring', 'Need complete rewiring for a 3-bedroom house including new distribution board and all sockets.', 2, 2, 45000.00, 'Mombasa, Nyali', '["Wiring", "Electrical Installation", "Panel Upgrade"]', '["https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=400","https://images.unsplash.com/photo-1497366216548-37526070297c?w=400","https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=400"]', 'open', TRUE, 5),
('job_3', 'Build Custom Wardrobe', 'Looking for a skilled carpenter to build a custom wardrobe for master bedroom. Modern design with sliding doors.', 3, 1, 35000.00, 'Nairobi, Karen', '["Custom Furniture", "Cabinetry", "Woodwork"]', '["https://images.unsplash.com/photo-1556909114-44e3e70034e2?w=400","https://images.unsplash.com/photo-1577140917170-285929fb55b7?w=400","https://images.unsplash.com/photo-1611269154421-4e27233ac5c7?w=400"]', 'open', FALSE, 2),
('job_4', 'Bathroom Tiles Installation', 'Need professional mason to install floor and wall tiles in two bathrooms. Premium ceramic tiles available.', 4, 3, 28000.00, 'Kisumu, Milimani', '["Tile Installation", "Masonry", "Waterproofing"]', '["https://images.unsplash.com/photo-1556909172-54557c7e4fb7?w=400","https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3?w=400","https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=400"]', 'open', TRUE, 4),
('job_5', 'Interior House Painting', 'Need to paint interior of 4-bedroom house. Premium paint materials available. Looking for professional finish.', 5, 1, 40000.00, 'Nairobi, Runda', '["Interior Painting", "Surface Prep", "Finishing"]', '["https://images.unsplash.com/photo-1562259949-e8e7689d7828?w=400","https://images.unsplash.com/photo-1579783902614-a3fb3927b6a5?w=400","https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=400"]', 'open', TRUE, 7),
('job_6', 'Metal Staircase Fabrication', 'Need custom metal staircase for commercial building. Modern design with safety rails.', 6, 2, 85000.00, 'Nairobi, Industrial Area', '["Metal Fabrication", "Welding", "Structural Work"]', '["https://images.unsplash.com/photo-1504307651254-35680f356dfd?w=400","https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=400","https://images.unsplash.com/photo-1533090368676-1fd25485db88?w=400"]', 'open', FALSE, 1),
('job_7', 'Fix Electrical Faults', 'Several power outlets not working and frequent fuse blowing. Need certified electrician to diagnose and fix.', 2, 3, 8000.00, 'Kisumu, CBD', '["Electrical Repair", "Diagnostics", "Wiring"]', '["https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=400","https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=400","https://images.unsplash.com/photo-1497366216548-37526070297c?w=400"]', 'open', FALSE, 2),
('job_8', 'Roof Repair After Storm', 'Roof damaged during recent storm. Need urgent repair to prevent further water damage. Flat roof section.', 7, 2, 25000.00, 'Mombasa, Beach Road', '["Roof Repair", "Waterproofing", "Construction"]', '["https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=400","https://images.unsplash.com/photo-1518780664697-55e3ad937233?w=400","https://images.unsplash.com/photo-1632778149955-e80f8ceca2e8?w=400"]', 'open', TRUE, 3);

-- Insert user sessions for fundis
INSERT INTO user_sessions (user_id, is_online, last_seen) VALUES
(1, TRUE, NOW()),
(2, TRUE, NOW()),
(3, TRUE, NOW()),
(4, TRUE, NOW()),
(5, TRUE, NOW()),
(6, TRUE, NOW()),
(7, FALSE, NOW());

-- Insert client records
INSERT INTO clients (user_id, jobs_posted, total_spent) VALUES
(1, 2, 80000.00),
(2, 2, 158000.00),
(3, 1, 28000.00);
