import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'models.dart';
import 'data.dart';
import 'components.dart';
import 'modals.dart';
import 'auth.dart';
import 'api_service.dart';
import 'nearby_map.dart';
import 'location_service.dart';

class FundiDashboard extends StatefulWidget {
  final Fundi? fundi;

  const FundiDashboard({super.key, this.fundi});

  @override
  State<FundiDashboard> createState() => _FundiDashboardState();
}

class _FundiDashboardState extends State<FundiDashboard> with TickerProviderStateMixin {
  // Get current user from widget parameter or API service
  // Try to get Fundi from widget first, otherwise use currentUser
  Fundi? get _currentFundi {
    if (widget.fundi != null) return widget.fundi;
    final user = ApiService.currentUser;
    if (user is Fundi) return user;
    return null;
  }
  
  User? get _currentUser => _currentFundi ?? ApiService.currentUser;
  
  // Shortcut for accessing user properties with null safety
  String get _userName => _currentFundi?.name ?? _currentUser?.name ?? 'Fundi';
  String get _userEmail => _currentFundi?.email ?? _currentUser?.email ?? '';
  String? get _userPhone => _currentFundi?.phone ?? _currentUser?.phone;
  String? get _userLocation => _currentFundi?.location ?? _currentUser?.location;
  String? get _userProfileImage => ApiService.getFullImageUrl(_currentFundi?.profileImage ?? _currentUser?.profileImage);
  DateTime get _userJoinedAt => _currentFundi?.joinedAt ?? _currentUser?.joinedAt ?? DateTime.now();
  bool get _userIsAvailable => _currentFundi?.isAvailable ?? true;
  bool get _userIsVerified => _currentFundi?.isVerified ?? false;
  String get _userTitle => _currentFundi?.title ?? '';
  String get _userBio => _currentFundi?.bio ?? '';
  double get _userHourlyRate => _currentFundi?.hourlyRate ?? 0.0;
  double get _userRating => _currentFundi?.rating ?? _currentUser?.rating ?? 0.0;
  List<String> get _userSkills => _currentFundi?.skills ?? [];
  List<PortfolioItem> get _userPortfolio => _currentFundi?.portfolio ?? [];
  double get _userEarnings => _currentFundi?.earnings ?? 0.0;
  
  int _selectedIndex = 0;
  bool _isSidebarExpanded = true;
  bool _isMobileMenuOpen = false;
  bool _showNotifications = false;
  
  late AnimationController _sidebarController;
  late Animation<double> _sidebarAnimation;
  
  // Mock data
  late List<Job> _availableJobs;
  late List<JobApplication> _myApplications;
  late List<Job> _myJobs;
  late List<Message> _messages;
  late List<AppNotification> _notifications;
  late List<Review> _reviewsReceived;
  
  // Profile editing
  bool _isEditingProfile = false;
  bool _isEditingSkills = false;
  bool _isAddingPortfolio = false;
  
  final _profileFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _titleController = TextEditingController();
  final _bioController = TextEditingController();
  final _hourlyRateController = TextEditingController();
  
  // Skills
  List<String> _selectedSkills = [];
  List<String> _availableSkillsList = [];
  String? _selectedSkillToAdd;
  final _newSkillController = TextEditingController();
  
  // Portfolio
  List<PortfolioItem> _portfolio = [];
  final _portfolioTitleController = TextEditingController();
  final _portfolioDescriptionController = TextEditingController();
  final _portfolioImageController = TextEditingController();
  
  // Image picker for profile picture
  final ImagePicker _imagePicker = ImagePicker();
  File? _selectedProfileImage;
  bool _isUploadingImage = false;
  
  // Filters for available jobs
  String _selectedCategory = 'All';
  String _searchQuery = '';
  RangeValues _budgetRange = const RangeValues(0, 100000);
  
  @override
  void initState() {
    super.initState();
    
    // Initialize animations
    _sidebarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _sidebarAnimation = CurvedAnimation(
      parent: _sidebarController,
      curve: Curves.easeInOut,
    );
    _sidebarController.forward();
    
    // Initialize lists to prevent LateInitializationError
    _availableJobs = [];
    _myApplications = [];
    _myJobs = [];
    _messages = [];
    _notifications = [];
    _reviewsReceived = [];
    
    // Load fundi data
    _loadFundiData();
    
    // Initialize profile controllers
    if (_currentFundi != null) {
      _nameController.text = _userName;
      _phoneController.text = _userPhone ?? '';
      _locationController.text = _userLocation ?? '';
      _titleController.text = _userTitle;
      _bioController.text = _userBio;
      _hourlyRateController.text = _userHourlyRate.toString();
      _selectedSkills = List.from(_userSkills);
      _portfolio = List.from(_userPortfolio);
    }
  }
  
  Future<void> _loadFundiData() async {
    // Load data from API
    final response = await ApiService.getFundiDashboard();
    
    if (response.success && response.data != null) {
      final dashboard = ApiFundiDashboard.fromJson(response.data);
      
      setState(() {
        // Get available jobs (excluding those applied to)
        _availableJobs = dashboard.availableJobs;
        
        // Get fundi's applications
        _myApplications = dashboard.myApplications;
        
        // Get jobs assigned to fundi
        _myJobs = dashboard.myJobs;
        
        // Get fundi's messages
        _messages = dashboard.messages;
        
        // Get fundi's notifications
        _notifications = dashboard.notifications;
        
        // Get reviews received
        _reviewsReceived = dashboard.reviews;
      });
    } else {
      // Fall back to mock data if API fails
      _loadMockData();
      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Using offline data: ${response.message}'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
    
    // Always load skills from API
    _loadSkills();
  }
  
  void _loadMockData() {
    final fundiId = _currentFundi?.id ?? _currentUser?.id ?? '';
    
    // Get available jobs (excluding those applied to)
    _availableJobs = MockData.jobs
        .where((job) => job.status == JobStatus.open)
        .toList();
    
    // Get fundi's applications
    _myApplications = MockData.applications
        .where((app) => app.fundiId == fundiId)
        .toList();
    
    // Get jobs assigned to fundi
    _myJobs = MockData.jobs
        .where((job) => job.assignedFundiId == fundiId)
        .toList();
    
    // Get fundi's messages
    _messages = MockData.messages
        .where((msg) => 
          msg.senderId == fundiId || 
          msg.receiverId == fundiId
        )
        .toList();
    
    // Get fundi's notifications
    _notifications = MockData.notifications
        .where((notif) => notif.userId == fundiId)
        .toList();
    
    // Get reviews received
    _reviewsReceived = MockData.reviews
        .where((review) => review.toUserId == fundiId)
        .toList();
  }
  
  Future<void> _loadSkills() async {
    // Load available skills from master list
    final skillsResponse = await ApiService.getAllSkills();
    if (skillsResponse.success && skillsResponse.data != null) {
      setState(() {
        _availableSkillsList = (skillsResponse.data as List)
            .map((s) => s['name'].toString())
            .toList();
      });
    }
    
    // Load fundi's current skills
    final mySkillsResponse = await ApiService.getMySkills();
    if (mySkillsResponse.success && mySkillsResponse.data != null) {
      setState(() {
        _selectedSkills = List<String>.from(mySkillsResponse.data as List);
      });
    }
  }
  
  Future<void> _addSkillFromDropdown() async {
    if (_selectedSkillToAdd != null && !_selectedSkills.contains(_selectedSkillToAdd)) {
      setState(() {
        _selectedSkills.add(_selectedSkillToAdd!);
        _selectedSkillToAdd = null;
      });
    }
  }
  
  Future<void> _addCustomSkill() async {
    final newSkill = _newSkillController.text.trim();
    if (newSkill.isEmpty) return;
    
    // Check if skill already exists in available list
    if (!_availableSkillsList.contains(newSkill)) {
      // Add to master list via API
      final response = await ApiService.addSkill(newSkill);
      if (response.success) {
        setState(() {
          _availableSkillsList.add(newSkill);
        });
      }
    }
    
    // Add to selected skills if not already there
    if (!_selectedSkills.contains(newSkill)) {
      setState(() {
        _selectedSkills.add(newSkill);
      });
    }
    
    _newSkillController.clear();
  }
  
  Future<void> _saveSkills() async {
    final response = await ApiService.updateMySkills(_selectedSkills);
    if (response.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Skills updated successfully'),
          backgroundColor: Color(0xFFB87333),
        ),
      );
      setState(() {
        _isEditingSkills = false;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response.message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  Future<void> _pickProfileImage() async {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () async {
                Navigator.pop(context);
                final XFile? image = await _imagePicker.pickImage(
                  source: ImageSource.camera,
                  maxWidth: 800,
                  maxHeight: 800,
                  imageQuality: 85,
                );
                if (image != null) {
                  setState(() {
                    _selectedProfileImage = File(image.path);
                  });
                  _uploadProfileImage();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () async {
                Navigator.pop(context);
                final XFile? image = await _imagePicker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 800,
                  maxHeight: 800,
                  imageQuality: 85,
                );
                if (image != null) {
                  setState(() {
                    _selectedProfileImage = File(image.path);
                  });
                  _uploadProfileImage();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
  
  Future<void> _uploadProfileImage() async {
    if (_selectedProfileImage == null) return;
    
    setState(() {
      _isUploadingImage = true;
    });
    
    final response = await ApiService.updateProfilePicture(_selectedProfileImage!.path);
    
    setState(() {
      _isUploadingImage = false;
    });
    
    if (response.success) {
      // Refresh user data
      _loadFundiData();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile picture updated successfully'),
          backgroundColor: Color(0xFFB87333),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response.message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  @override
  void dispose() {
    _sidebarController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _titleController.dispose();
    _bioController.dispose();
    _hourlyRateController.dispose();
    _newSkillController.dispose();
    _portfolioTitleController.dispose();
    _portfolioDescriptionController.dispose();
    _portfolioImageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          bool isMobile = constraints.maxWidth < 800;
          bool isTablet = constraints.maxWidth >= 800 && constraints.maxWidth < 1200;
          
          // Auto collapse sidebar on mobile
          if (isMobile && _isSidebarExpanded) {
            _isSidebarExpanded = false;
          }
          
          return Row(
            children: [
              // Sidebar
              if (!isMobile || _isMobileMenuOpen)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: _isSidebarExpanded ? (isTablet ? 220 : 260) : 80,
                  child: _buildSidebar(isMobile, isTablet),
                ),
              
              // Main Content
              Expanded(
                child: Container(
                  color: const Color(0xFFF5F5F5),
                  child: Column(
                    children: [
                      // Top Bar
                      _buildTopBar(isMobile),
                      
                      // Main Content Area
                      Expanded(
                        child: _buildMainContent(isMobile, isTablet),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
  
  // ==================== SIDEBAR ====================
  
  Widget _buildSidebar(bool isMobile, bool isTablet) {
    // Calculate profile completion percentage
    int profileCompletion = _calculateProfileCompletion();
    // Get status bar height for proper spacing on mobile
    final statusBarHeight = MediaQuery.of(context).padding.top;
    
    return Container(
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2C2C2C),
            Color(0xFF3A3A3A),
            Color(0xFF2C2C2C),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          // Add spacing for status bar on mobile
          if (isMobile) SizedBox(height: statusBarHeight),
          
          // Logo area
          Container(
            height: isMobile ? 80 : 80,
            padding: EdgeInsets.symmetric(
              horizontal: _isSidebarExpanded ? 20 : 8,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB87333), Color(0xFFCD7F32)],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.build,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                if (_isSidebarExpanded) ...[
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'FUNDI\nDASHBOARD',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          
          const Divider(color: Colors.white24, height: 1),
          
          // Profile completion bar
          if (_isSidebarExpanded) ...[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Profile Completion',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '$profileCompletion%',
                        style: const TextStyle(
                          color: Color(0xFFB87333),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: profileCompletion / 100,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFB87333)),
                      minHeight: 6,
                    ),
                  ),
                ],
              ),
            ),
          ],
          
          // Menu Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 20),
              children: [
                _buildSidebarItem(
                  index: 0,
                  icon: Icons.dashboard,
                  label: 'Dashboard',
                  isMobile: isMobile,
                ),
                _buildSidebarItem(
                  index: 1,
                  icon: Icons.work,
                  label: 'Available Jobs',
                  badge: _availableJobs.length,
                  isMobile: isMobile,
                ),
                _buildSidebarItem(
                  index: 2,
                  icon: Icons.assignment,
                  label: 'My Applications',
                  badge: _myApplications.length,
                  isMobile: isMobile,
                ),
                _buildSidebarItem(
                  index: 3,
                  icon: Icons.build_circle,
                  label: 'My Jobs',
                  badge: _myJobs.length,
                  isMobile: isMobile,
                ),
                _buildSidebarItem(
                  index: 4,
                  icon: Icons.message,
                  label: 'Messages',
                  badge: _messages.length,
                  isMobile: isMobile,
                ),
                _buildSidebarItem(
                  index: 5,
                  icon: Icons.star,
                  label: 'Reviews',
                  badge: _reviewsReceived.length,
                  isMobile: isMobile,
                ),
                _buildSidebarItem(
                  index: 6,
                  icon: Icons.location_on,
                  label: 'Nearby Clients',
                  isMobile: isMobile,
                ),
                _buildSidebarItem(
                  index: 7,
                  icon: Icons.person,
                  label: 'Profile',
                  isMobile: isMobile,
                ),
                _buildSidebarItem(
                  index: 8,
                  icon: Icons.settings,
                  label: 'Settings',
                  isMobile: isMobile,
                ),
              ],
            ),
          ),
          
          // Expand/Collapse button (desktop only)
          if (!isMobile)
            Container(
              padding: const EdgeInsets.all(16),
              child: IconButton(
                icon: Icon(
                  _isSidebarExpanded ? Icons.chevron_left : Icons.chevron_right,
                  color: Colors.white54,
                ),
                onPressed: () {
                  setState(() {
                    _isSidebarExpanded = !_isSidebarExpanded;
                  });
                },
              ),
            ),
        ],
      ),
    );
  }
  
  Widget _buildSidebarItem({
    required int index,
    required IconData icon,
    required String label,
    int? badge,
    required bool isMobile,
  }) {
    bool isSelected = _selectedIndex == index;
    
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedIndex = index;
            if (isMobile) {
              _isMobileMenuOpen = false;
            }
          });
        },
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: _isSidebarExpanded ? 20 : 16,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFB87333).withOpacity(0.2)
                : Colors.transparent,
            border: Border(
              left: isSelected
                  ? const BorderSide(color: Color(0xFFB87333), width: 3)
                  : BorderSide.none,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected ? const Color(0xFFB87333) : Colors.white54,
                size: 20,
              ),
              if (_isSidebarExpanded) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
                    ),
                  ),
                ),
                if (badge != null && badge > 0)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFB87333),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      badge.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
  
  // ==================== TOP BAR ====================
  
  Widget _buildTopBar(bool isMobile) {
    // Get status bar height for proper spacing on mobile
    final statusBarHeight = MediaQuery.of(context).padding.top;
    final topBarHeight = isMobile ? (70 + statusBarHeight) : 70.0;
    
    return Container(
      height: topBarHeight,
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: isMobile ? statusBarHeight : 0,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Mobile menu button
          if (isMobile)
            IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () {
                setState(() {
                  _isMobileMenuOpen = !_isMobileMenuOpen;
                });
              },
            ),
          
          const SizedBox(width: 16),
          
          // Page title
          Text(
            _getPageTitle(),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          
          const Spacer(),
          
          // Availability toggle
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _userIsAvailable 
                  ? Colors.green.withOpacity(0.1)
                  : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _userIsAvailable ? Colors.green : Colors.grey,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _userIsAvailable ? 'Available' : 'Unavailable',
                  style: TextStyle(
                    fontSize: 12,
                    color: _userIsAvailable ? Colors.green : Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          
          // Notifications
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () {
                  setState(() {
                    _showNotifications = !_showNotifications;
                  });
                },
              ),
              if (_notifications.where((n) => !n.isRead).isNotEmpty)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      _notifications.where((n) => !n.isRead).length.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          
          // User avatar
          PopupMenuButton(
            offset: const Offset(0, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person, size: 18),
                    SizedBox(width: 8),
                    Text('My Profile'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings, size: 18),
                    SizedBox(width: 8),
                    Text('Settings'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 18),
                    SizedBox(width: 8),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              if (value == 'profile') {
                setState(() => _selectedIndex = 7);
              } else if (value == 'settings') {
                setState(() => _selectedIndex = 8);
              } else if (value == 'logout') {
                _showLogoutConfirmation();
              }
            },
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFB87333), width: 2),
              ),
              child: CircleAvatar(
                radius: 18,
                backgroundImage: _userProfileImage != null
                    ? CachedNetworkImageProvider(_userProfileImage!)
                    : null,
                child: _userProfileImage == null
                    ? Text(_userName[0])
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  // ==================== MAIN CONTENT ====================
  
  Widget _buildMainContent(bool isMobile, bool isTablet) {
    switch (_selectedIndex) {
      case 0:
        return _buildDashboard(isMobile, isTablet);
      case 1:
        return _buildAvailableJobs(isMobile, isTablet);
      case 2:
        return _buildMyApplications(isMobile);
      case 3:
        return _buildMyJobs(isMobile);
      case 4:
        return _buildMessages(isMobile);
      case 5:
        return _buildReviews(isMobile);
      case 6:
        return _buildNearbyClients(isMobile);
      case 7:
        return _buildProfile(isMobile);
      case 8:
        return _buildSettings(isMobile);
      default:
        return _buildDashboard(isMobile, isTablet);
    }
  }
  
  // ==================== DASHBOARD ====================
  
  Widget _buildDashboard(bool isMobile, bool isTablet) {
    // Calculate stats
    int pendingApplications = _myApplications
        .where((a) => a.status == ApplicationStatus.pending)
        .length;
    int activeJobs = _myJobs.where((j) => j.status == JobStatus.inProgress).length;
    int completedJobs = _myJobs.where((j) => j.status == JobStatus.completed).length;
    double totalEarnings = _userEarnings;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome message
          Text(
            'Welcome back, ${_userName.split(' ')[0]}!',
            style: TextStyle(
              fontSize: isMobile ? 18 : 24,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Here\'s your work summary',
            style: TextStyle(
              fontSize: isMobile ? 12 : 14,
              color: Colors.grey.shade600,
            ),
          ),
          
          SizedBox(height: isMobile ? 16 : 24),
          
          // Stats Grid
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: isMobile ? 2 : (isTablet ? 3 : 4),
            childAspectRatio: isMobile ? 1.3 : 1.5,
            mainAxisSpacing: isMobile ? 10 : 16,
            crossAxisSpacing: isMobile ? 10 : 16,
            children: [
              StatsCard(
                title: 'Available Jobs',
                value: _availableJobs.length.toString(),
                icon: Icons.work,
                color: Colors.blue,
              ),
              StatsCard(
                title: 'Applications',
                value: pendingApplications.toString(),
                icon: Icons.assignment,
                color: Colors.orange,
              ),
              StatsCard(
                title: 'Active Jobs',
                value: activeJobs.toString(),
                icon: Icons.build,
                color: Colors.green,
              ),
              StatsCard(
                title: 'Completed',
                value: completedJobs.toString(),
                icon: Icons.check_circle,
                color: Colors.purple,
              ),
              StatsCard(
                title: 'Total Earnings',
                value: MockData.formatCurrency(totalEarnings),
                icon: Icons.attach_money,
                color: const Color(0xFFB87333),
              ),
              StatsCard(
                title: 'Rating',
                value: _userRating.toStringAsFixed(1),
                icon: Icons.star,
                color: Colors.amber,
              ),
            ],
          ),
          
          SizedBox(height: isMobile ? 16 : 24),
          
          // Recent Activity
          if (_myApplications.isNotEmpty) ...[
            Text(
              'Recent Applications',
              style: TextStyle(
                fontSize: isMobile ? 14 : 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C2C2C),
              ),
            ),
            SizedBox(height: isMobile ? 10 : 16),
            
            ..._myApplications.take(3).map((app) => _buildApplicationTile(app, isMobile)),
          ],
          
          if (_reviewsReceived.isNotEmpty) ...[
            SizedBox(height: isMobile ? 16 : 24),
            Text(
              'Recent Reviews',
              style: TextStyle(
                fontSize: isMobile ? 14 : 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C2C2C),
              ),
            ),
            SizedBox(height: isMobile ? 10 : 16),
            
            ..._reviewsReceived.take(2).map((review) => Padding(
              padding: EdgeInsets.only(bottom: isMobile ? 8 : 12),
              child: ReviewCard(review: review),
            )),
          ],
        ],
      ),
    );
  }
  
  // ==================== AVAILABLE JOBS ====================
  
  Widget _buildAvailableJobs(bool isMobile, bool isTablet) {
    // Apply filters
    var filteredJobs = _availableJobs.where((job) {
      // Category filter
      if (_selectedCategory != 'All' && job.categoryId != _selectedCategory) {
        return false;
      }
      
      // Budget filter
      if (job.budget < _budgetRange.start || job.budget > _budgetRange.end) {
        return false;
      }
      
      // Search query
      if (_searchQuery.isNotEmpty) {
        return job.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
               job.description.toLowerCase().contains(_searchQuery.toLowerCase());
      }
      
      return true;
    }).toList();

    return Column(
      children: [
        // Filters bar
        Container(
          padding: EdgeInsets.all(isMobile ? 16 : 24),
          color: Colors.white,
          child: Column(
            children: [
              // Search
              TextField(
                decoration: InputDecoration(
                  hintText: 'Search jobs...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              ),
              
              const SizedBox(height: 16),
              
              // Category chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const Text('Category: ', style: TextStyle(fontSize: 12)),
                    const SizedBox(width: 8),
                    ..._buildCategoryChips(),
                  ],
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Budget range
              Row(
                children: [
                  const Text('Budget Range: ', style: TextStyle(fontSize: 12)),
                  Expanded(
                    child: RangeSlider(
                      values: _budgetRange,
                      min: 0,
                      max: 100000,
                      divisions: 10,
                      labels: RangeLabels(
                        MockData.formatCurrency(_budgetRange.start),
                        MockData.formatCurrency(_budgetRange.end),
                      ),
                      onChanged: (values) {
                        setState(() {
                          _budgetRange = values;
                        });
                      },
                      activeColor: const Color(0xFFB87333),
                    ),
                  ),
                ],
              ),
              
              // Results count
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${filteredJobs.length} jobs found',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedCategory = 'All';
                        _searchQuery = '';
                        _budgetRange = const RangeValues(0, 100000);
                      });
                    },
                    child: const Text('Clear Filters'),
                  ),
                ],
              ),
            ],
          ),
        ),
        
        const Divider(height: 1),
        
        // Jobs list
        Expanded(
          child: filteredJobs.isEmpty
              ? _buildEmptyState(
                  icon: Icons.work_outline,
                  title: 'No Jobs Found',
                  message: 'Try adjusting your filters',
                )
              : GridView.builder(
                  padding: EdgeInsets.all(isMobile ? 16 : 24),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isMobile ? 1 : (isTablet ? 2 : 3),
                    childAspectRatio: 1.3,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                  ),
                  itemCount: filteredJobs.length,
                  itemBuilder: (context, index) {
                    final job = filteredJobs[index];
                    final hasApplied = _myApplications.any((app) => app.jobId == job.id);
                    
                    return Stack(
                      children: [
                        JobCard(
                          job: job,
                          onTap: () => context.showJobDetails(job, onApplicationSubmitted: _loadFundiData),
                        ),
                        if (hasApplied)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'APPLIED',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
  
  List<Widget> _buildCategoryChips() {
    final categories = ['All', ...MockData.categories.map((c) => c.id)];
    return categories.map((category) {
      bool isSelected = _selectedCategory == category;
      String label = category == 'All' ? 'All' : 
          MockData.categories.firstWhere((c) => c.id == category).name;
      
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilterChip(
          label: Text(label),
          selected: isSelected,
          onSelected: (selected) {
            setState(() {
              _selectedCategory = category;
            });
          },
          backgroundColor: Colors.white,
          selectedColor: const Color(0xFFB87333).withOpacity(0.2),
          checkmarkColor: const Color(0xFFB87333),
        ),
      );
    }).toList();
  }
  
  // ==================== MY APPLICATIONS ====================
  
  Widget _buildMyApplications(bool isMobile) {
    if (_myApplications.isEmpty) {
      return _buildEmptyState(
        icon: Icons.assignment_outlined,
        title: 'No Applications',
        message: 'You haven\'t applied to any jobs yet',
        buttonText: 'Browse Jobs',
        onPressed: () => setState(() => _selectedIndex = 1),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      itemCount: _myApplications.length,
      itemBuilder: (context, index) {
        final application = _myApplications[index];
        final job = _availableJobs.firstWhere(
          (j) => j.id == application.jobId,
          orElse: () => Job(
            id: application.jobId,
            title: 'Job #${application.jobId}',
            description: '',
            categoryId: '',
            clientId: '',
            budget: 0,
            location: '',
            postedAt: DateTime.now(),
            status: JobStatus.open,
          ),
        );
        
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  // Job icon
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB87333).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.work, color: Color(0xFFB87333), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2C2C2C),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Bid: ${MockData.formatCurrency(application.proposedBid)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Status
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getApplicationStatusColor(application.status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _getApplicationStatusText(application.status),
                      style: TextStyle(
                        fontSize: 11,
                        color: _getApplicationStatusColor(application.status),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Cover letter preview
              Text(
                application.coverLetter,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade700,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              
              const SizedBox(height: 12),
              
              // Applied date
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.access_time, size: 12, color: Colors.grey.shade400),
                  const SizedBox(width: 4),
                  Text(
                    'Applied ${MockData.formatDate(application.appliedAt)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
  
  // ==================== MY JOBS ====================
  
  Widget _buildMyJobs(bool isMobile) {
    if (_myJobs.isEmpty) {
      return _buildEmptyState(
        icon: Icons.build_outlined,
        title: 'No Jobs Assigned',
        message: 'You don\'t have any active or completed jobs',
        buttonText: 'Browse Jobs',
        onPressed: () => setState(() => _selectedIndex = 1),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          // Tabs
          Container(
            color: Colors.white,
            child: const TabBar(
              labelColor: Color(0xFFB87333),
              unselectedLabelColor: Colors.grey,
              indicatorColor: Color(0xFFB87333),
              tabs: [
                Tab(text: 'Active'),
                Tab(text: 'Completed'),
                Tab(text: 'All'),
              ],
            ),
          ),
          
          Expanded(
            child: TabBarView(
              children: [
                // Active jobs
                _buildJobList(_myJobs.where((j) => j.status == JobStatus.inProgress).toList(), isMobile),
                // Completed jobs
                _buildJobList(_myJobs.where((j) => j.status == JobStatus.completed).toList(), isMobile),
                // All jobs
                _buildJobList(_myJobs, isMobile),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildJobList(List<Job> jobs, bool isMobile) {
    if (jobs.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Icons.work_outline,
          title: 'No Jobs',
          message: 'No jobs in this category',
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      itemCount: jobs.length,
      itemBuilder: (context, index) {
        final job = jobs[index];
        // Use client info from job if available
        final clientName = job.clientName ?? MockData.getClientById(job.clientId)?.name ?? 'Unknown';
        final clientImage = job.clientImage ?? MockData.getClientById(job.clientId)?.profileImage;
        final client = MockData.getClientById(job.clientId);
        
        return Container(
          margin: EdgeInsets.only(bottom: isMobile ? 10 : 12),
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: isMobile ? 16 : 20,
                    backgroundImage: client?.profileImage != null
                        ? CachedNetworkImageProvider(client!.profileImage!)
                        : null,
                    child: client?.profileImage == null
                        ? Text(client?.name[0] ?? '?', style: TextStyle(fontSize: isMobile ? 12 : 14))
                        : null,
                  ),
                  SizedBox(width: isMobile ? 8 : 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          job.title,
                          style: TextStyle(
                            fontSize: isMobile ? 12 : 14,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF2C2C2C),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: isMobile ? 1 : 2),
                        Text(
                          client?.name ?? 'Unknown',
                          style: TextStyle(
                            fontSize: isMobile ? 10 : 12,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 8, vertical: isMobile ? 3 : 4),
                    decoration: BoxDecoration(
                      color: _getJobStatusColor(job.status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _getJobStatusText(job.status),
                      style: TextStyle(
                        fontSize: isMobile ? 9 : 11,
                        color: _getJobStatusColor(job.status),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              
              SizedBox(height: isMobile ? 8 : 12),
              
              // Budget
              if (job.status == JobStatus.inProgress)
                isMobile
                    ? Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                'Budget: ',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              Text(
                                MockData.formatCurrency(job.budget),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFB87333),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: PrimaryButton(
                              text: 'Mark Complete',
                              onPressed: () {
                                _showCompleteConfirmation(job);
                              },
                              height: 36,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Budget: ${MockData.formatCurrency(job.budget)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB87333),
                            ),
                          ),
                          PrimaryButton(
                            text: 'Mark Complete',
                            onPressed: () {
                              _showCompleteConfirmation(job);
                            },
                            height: 36,
                          ),
                        ],
                      )
              else
                Row(
                  children: [
                    Text(
                      'Budget: ',
                      style: TextStyle(
                        fontSize: isMobile ? 11 : 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    Text(
                      MockData.formatCurrency(job.budget),
                      style: TextStyle(
                        fontSize: isMobile ? 12 : 13,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFB87333),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
  
  // ==================== MESSAGES ====================
  
  Widget _buildMessages(bool isMobile) {
    if (_messages.isEmpty) {
      return _buildEmptyState(
        icon: Icons.message_outlined,
        title: 'No Messages',
        message: 'Your conversations will appear here',
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];
        // Use other user info from API if available, otherwise fall back to MockData
        final otherUserId = message.senderId == (_currentFundi?.id ?? _currentUser?.id)
            ? message.receiverId
            : message.senderId;
        final otherUser = message.otherUserName != null
            ? User(
                id: message.otherUserId ?? otherUserId,
                name: message.otherUserName!,
                email: '',
                phone: '',
                role: message.otherUserRole == 'fundi' ? UserRole.fundi : UserRole.client,
                profileImage: message.otherUserImage,
                joinedAt: DateTime.now(),
              )
            : MockData.getUserById(otherUserId);
        
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundImage: otherUser?.profileImage != null
                  ? CachedNetworkImageProvider(otherUser!.profileImage!)
                  : null,
            ),
            title: Text(
              otherUser?.name ?? 'Unknown',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C2C2C),
              ),
            ),
            subtitle: Text(
              message.content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Text(
              MockData.formatDate(message.timestamp),
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade500,
              ),
            ),
            onTap: () {
              context.showMessageModal(
                otherUser!.id,
                jobId: message.jobId,
                recipientName: otherUser.name,
                recipientImage: otherUser.profileImage,
              );
            },
          ),
        );
      },
    );
  }
  
  // ==================== NEARBY CLIENTS ====================
  
  Widget _buildNearbyClients(bool isMobile) {
    return const NearbyUsersMap(isClient: false);
  }
  
  // ==================== REVIEWS ====================
  
  Widget _buildReviews(bool isMobile) {
    if (_reviewsReceived.isEmpty) {
      return _buildEmptyState(
        icon: Icons.star_outline,
        title: 'No Reviews Yet',
        message: 'Complete jobs to receive reviews from clients',
      );
    }

    // Calculate average rating
    double avgRating = _reviewsReceived.isEmpty 
        ? 0 
        : _reviewsReceived.map((r) => r.rating).reduce((a, b) => a + b) / _reviewsReceived.length;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rating summary
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Column(
                  children: [
                    Text(
                      avgRating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFB87333),
                      ),
                    ),
                    const Text(
                      'out of 5',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RatingStars(rating: avgRating, size: 20),
                      const SizedBox(height: 8),
                      Text(
                        'Based on ${_reviewsReceived.length} reviews',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Reviews list
          const Text(
            'Client Reviews',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 16),
          
          ..._reviewsReceived.map((review) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ReviewCard(review: review, showJobInfo: true),
          )),
        ],
      ),
    );
  }
  
  // ==================== PROFILE ====================
  
  Widget _buildProfile(bool isMobile) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with edit button
            Row(
              children: [
                const Text(
                  'My Profile',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const Spacer(),
                if (!_isEditingProfile && !_isEditingSkills && !_isAddingPortfolio)
                  Row(
                    children: [
                      SecondaryButton(
                        text: 'Edit Profile',
                        onPressed: () {
                          setState(() {
                            _isEditingProfile = true;
                          });
                        },
                        icon: Icons.edit,
                        height: 40,
                      ),
                      const SizedBox(width: 8),
                      SecondaryButton(
                        text: 'Manage Skills',
                        onPressed: () {
                          // Load skills before entering edit mode
                          _loadSkills();
                          setState(() {
                            _isEditingSkills = true;
                          });
                        },
                        icon: Icons.build,
                        height: 40,
                      ),
                    ],
                  ),
              ],
            ),
            
            const SizedBox(height: 24),
            
            // Profile sections
            if (_isEditingProfile)
              _buildProfileEdit()
            else if (_isEditingSkills)
              _buildSkillsEdit()
            else if (_isAddingPortfolio)
              _buildPortfolioAdd()
            else
              _buildProfileView(),
            
            const SizedBox(height: 24),
            
            // Portfolio section
            if (!_isEditingProfile && !_isEditingSkills && !_isAddingPortfolio) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Portfolio',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C2C2C),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _isAddingPortfolio = true;
                      });
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Add Item'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              if (_portfolio.isEmpty)
                Center(
                  child: EmptyState(
                    icon: Icons.work,
                    title: 'No Portfolio Items',
                    message: 'Add your work samples to attract more clients',
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isMobile ? 1 : (isMobile ? 2 : 3),
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.2,
                  ),
                  itemCount: _portfolio.length,
                  itemBuilder: (context, index) {
                    final item = _portfolio[index];
                    return _buildPortfolioItem(item);
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
  
  Widget _buildProfileView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Avatar
          Center(
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 60,
                  backgroundImage: _userProfileImage != null
                      ? CachedNetworkImageProvider(_userProfileImage!)
                      : null,
                  child: _userProfileImage == null
                      ? Text(
                          _userName[0],
                          style: const TextStyle(fontSize: 40),
                        )
                      : null,
                ),
                if (_userIsVerified)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.verified,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Info rows
          _buildInfoRow(Icons.person, 'Full Name', _userName),
          _buildInfoRow(Icons.work, 'Title', _userTitle),
          _buildInfoRow(Icons.email, 'Email', _userEmail),
          _buildInfoRow(Icons.phone, 'Phone', _userPhone ?? ''),
          if (_userLocation != null)
            _buildInfoRow(Icons.location_on, 'Location', _userLocation!),
          _buildInfoRow(Icons.attach_money, 'Hourly Rate', 
              MockData.formatCurrency(_userHourlyRate)),
          _buildInfoRow(Icons.calendar_today, 'Member Since', 
              '${_userJoinedAt.day}/${_userJoinedAt.month}/${_userJoinedAt.year}'),
          
          const SizedBox(height: 16),
          
          // Bio
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'About Me',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _userBio,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildProfileEdit() {
    return Form(
      key: _profileFormKey,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            // Avatar edit
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 60,
                    backgroundImage: _userProfileImage != null
                        ? CachedNetworkImageProvider(_userProfileImage!)
                        : null,
                    child: _userProfileImage == null
                        ? Text(
                            _userName[0],
                            style: const TextStyle(fontSize: 40),
                          )
                        : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _pickProfileImage,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFB87333),
                          shape: BoxShape.circle,
                        ),
                        child: _isUploadingImage
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                                size: 20,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Edit fields
            CustomTextField(
              controller: _nameController,
              label: 'Full Name',
              prefixIcon: Icons.person,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your name';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 16),
            
            CustomTextField(
              controller: _titleController,
              label: 'Professional Title',
              prefixIcon: Icons.work,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your title';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 16),
            
            CustomTextField(
              controller: _phoneController,
              label: 'Phone Number',
              prefixIcon: Icons.phone,
              keyboardType: TextInputType.phone,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your phone number';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 16),
            
            CustomTextField(
              controller: _locationController,
              label: 'Location',
              prefixIcon: Icons.location_on,
            ),
            
            const SizedBox(height: 16),
            
            CustomTextField(
              controller: _hourlyRateController,
              label: 'Hourly Rate (KSh)',
              prefixIcon: Icons.attach_money,
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your hourly rate';
                }
                if (double.tryParse(value) == null) {
                  return 'Invalid amount';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 16),
            
            CustomTextField(
              controller: _bioController,
              label: 'Bio',
              prefixIcon: Icons.description,
              maxLines: 4,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your bio';
                }
                if (value.length < 20) {
                  return 'Bio must be at least 20 characters';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 24),
            
            // Buttons
            Row(
              children: [
                Expanded(
                  child: OutlineButton(
                    text: 'Cancel',
                    onPressed: () {
                      setState(() {
                        _isEditingProfile = false;
                        // Reset controllers
                        _nameController.text = _userName;
                        _titleController.text = _userTitle;
                        _phoneController.text = _userPhone ?? '';
                        _locationController.text = _userLocation ?? '';
                        _hourlyRateController.text = _userHourlyRate.toString();
                        _bioController.text = _userBio;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    text: 'Save Changes',
                    onPressed: () {
                      if (_profileFormKey.currentState!.validate()) {
                        // Simulate save
                        setState(() {
                          _isEditingProfile = false;
                        });
                        
                        // Show success message
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Profile updated successfully'),
                            backgroundColor: Color(0xFFB87333),
                          ),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildSkillsEdit() {
    // Filter out skills that are already selected
    final availableSkillsToSelect = _availableSkillsList
        .where((s) => !_selectedSkills.contains(s))
        .toList();
    
    // Show loading if skills are still being fetched
    if (_availableSkillsList.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            color: Color(0xFFB87333),
          ),
        ),
      );
    }
    
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your Skills',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Select skills from the dropdown or add your own custom skills',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 16),
          
          // Current skills
          if (_selectedSkills.isNotEmpty) ...[
            const Text(
              'Selected Skills:',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF2C2C2C),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _selectedSkills.map((skill) {
                return Chip(
                  label: Text(skill),
                  onDeleted: () {
                    setState(() {
                      _selectedSkills.remove(skill);
                    });
                  },
                  deleteIconColor: const Color(0xFFB87333),
                  backgroundColor: const Color(0xFFB87333).withOpacity(0.1),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
          ],
          
          // Add skill from dropdown
          const Text(
            'Add Skill from List:',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedSkillToAdd,
                  decoration: InputDecoration(
                    hintText: 'Select a skill',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: availableSkillsToSelect.map((skill) {
                    return DropdownMenuItem(
                      value: skill,
                      child: Text(skill),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedSkillToAdd = value;
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _selectedSkillToAdd != null ? _addSkillFromDropdown : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB87333),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                child: const Text('Add'),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // Divider with "or" text
          Row(
            children: [
              Expanded(child: Divider(color: Colors.grey.shade300)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'OR',
                  style: TextStyle(
                    color: Colors.grey.shade500,
                    fontSize: 12,
                  ),
                ),
              ),
              Expanded(child: Divider(color: Colors.grey.shade300)),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // Add custom skill
          const Text(
            'Add Custom Skill:',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'If your skill is not in the list, add it here. It will be available for other fundis too.',
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newSkillController,
                  decoration: InputDecoration(
                    hintText: 'Enter custom skill',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onSubmitted: (_) => _addCustomSkill(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.add_circle, color: Color(0xFFB87333)),
                onPressed: _addCustomSkill,
                tooltip: 'Add custom skill',
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Buttons
          Row(
            children: [
              Expanded(
                child: OutlineButton(
                  text: 'Cancel',
                  onPressed: () {
                    setState(() {
                      _isEditingSkills = false;
                      _loadSkills(); // Reload skills from API
                    });
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  text: 'Save Skills',
                  onPressed: _saveSkills,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildPortfolioAdd() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Add Portfolio Item',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 20),
          
          CustomTextField(
            controller: _portfolioTitleController,
            label: 'Project Title',
            prefixIcon: Icons.title,
          ),
          
          const SizedBox(height: 16),
          
          CustomTextField(
            controller: _portfolioDescriptionController,
            label: 'Description',
            prefixIcon: Icons.description,
            maxLines: 3,
          ),
          
          const SizedBox(height: 16),
          
          CustomTextField(
            controller: _portfolioImageController,
            label: 'Image URL',
            prefixIcon: Icons.image,
          ),
          
          const SizedBox(height: 24),
          
          Row(
            children: [
              Expanded(
                child: OutlineButton(
                  text: 'Cancel',
                  onPressed: () {
                    setState(() {
                      _isAddingPortfolio = false;
                      _portfolioTitleController.clear();
                      _portfolioDescriptionController.clear();
                      _portfolioImageController.clear();
                    });
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  text: 'Add Item',
                  onPressed: () {
                    // Create new portfolio item
                    final newItem = PortfolioItem(
                      id: 'portfolio_${DateTime.now().millisecondsSinceEpoch}',
                      title: _portfolioTitleController.text,
                      description: _portfolioDescriptionController.text,
                      imageUrl: _portfolioImageController.text,
                      completedAt: DateTime.now(),
                    );
                    
                    setState(() {
                      _portfolio.add(newItem);
                      _isAddingPortfolio = false;
                      _portfolioTitleController.clear();
                      _portfolioDescriptionController.clear();
                      _portfolioImageController.clear();
                    });
                    
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Portfolio item added'),
                        backgroundColor: Color(0xFFB87333),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildPortfolioItem(PortfolioItem item) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            child: CachedNetworkImage(
              imageUrl: item.imageUrl,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                height: 120,
                color: Colors.grey.shade200,
                child: const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              errorWidget: (context, url, error) => Container(
                height: 120,
                color: Colors.grey.shade200,
                child: const Icon(Icons.image, color: Colors.grey),
              ),
            ),
          ),
          
          // Details
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.description,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  // ==================== SETTINGS ====================
  
  Widget _buildSettings(bool isMobile) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Settings',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C2C2C),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Manage your account preferences',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Settings sections
            _buildSettingsSection(
              'Notifications',
              [
                _buildSettingSwitch(
                  'Email Notifications',
                  'Receive job updates via email',
                  true,
                ),
                _buildSettingSwitch(
                  'Push Notifications',
                  'Get instant alerts on your device',
                  true,
                ),
                _buildSettingSwitch(
                  'Application Alerts',
                  'Get notified when your applications are viewed',
                  true,
                ),
                _buildSettingSwitch(
                  'Marketing Emails',
                  'Receive promotional offers',
                  false,
                ),
              ],
            ),
            
            const SizedBox(height: 24),
            
            _buildSettingsSection(
              'Availability',
              [
                _buildSettingSwitch(
                  'Available for Work',
                  'Show your profile in search results',
                  _userIsAvailable,
                ),
                ListTile(
                  leading: const Icon(Icons.timer, color: Color(0xFFB87333)),
                  title: const Text('Working Hours'),
                  subtitle: const Text('Set your availability schedule'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    // Show working hours modal
                  },
                ),
              ],
            ),
            
            const SizedBox(height: 24),
            
            _buildSettingsSection(
              'Account',
              [
                ListTile(
                  leading: const Icon(Icons.lock, color: Color(0xFFB87333)),
                  title: const Text('Change Password'),
                  subtitle: const Text('Update your password regularly'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    // Show change password modal
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: const Text('Delete Account'),
                  subtitle: const Text('Permanently remove your account'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    _showDeleteConfirmation();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildSettingsSection(String title, List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C2C2C),
              ),
            ),
          ),
          const Divider(height: 1),
          ...children,
        ],
      ),
    );
  }
  
  Widget _buildSettingSwitch(String title, String subtitle, bool value) {
    return SwitchListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      onChanged: (newValue) {
        // Handle change
      },
      activeColor: const Color(0xFFB87333),
    );
  }
  
  // ==================== HELPER WIDGETS ====================
  
  Widget _buildApplicationTile(JobApplication application, [bool isMobile = false]) {
    final job = _availableJobs.firstWhere(
      (j) => j.id == application.jobId,
      orElse: () => Job(
        id: application.jobId,
        title: 'Job #${application.jobId}',
        description: '',
        categoryId: '',
        clientId: '',
        budget: 0,
        location: '',
        postedAt: DateTime.now(),
        status: JobStatus.open,
      ),
    );
    
    return Container(
      margin: EdgeInsets.only(bottom: isMobile ? 6 : 8),
      padding: EdgeInsets.all(isMobile ? 10 : 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isMobile ? 6 : 8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(isMobile ? 6 : 8),
            decoration: BoxDecoration(
              color: const Color(0xFFB87333).withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(Icons.work, color: const Color(0xFFB87333), size: isMobile ? 14 : 16),
          ),
          SizedBox(width: isMobile ? 8 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  job.title,
                  style: TextStyle(
                    fontSize: isMobile ? 11 : 13,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF2C2C2C),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Bid: ${MockData.formatCurrency(application.proposedBid)}',
                  style: TextStyle(
                    fontSize: isMobile ? 9 : 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 8, vertical: isMobile ? 3 : 4),
            decoration: BoxDecoration(
              color: _getApplicationStatusColor(application.status).withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _getApplicationStatusText(application.status),
              style: TextStyle(
                fontSize: isMobile ? 8 : 10,
                color: _getApplicationStatusColor(application.status),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade400),
          const SizedBox(width: 12),
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF2C2C2C),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
    String? buttonText,
    VoidCallback? onPressed,
  }) {
    return Center(
      child: EmptyState(
        icon: icon,
        title: title,
        message: message,
        buttonText: buttonText,
        onButtonPressed: onPressed,
      ),
    );
  }
  
  // ==================== HELPER METHODS ====================
  
  int _calculateProfileCompletion() {
    int total = 0;
    if (_userName.isNotEmpty) total += 20;
    if (_userTitle.isNotEmpty) total += 15;
    if (_userBio.isNotEmpty) total += 20;
    if (_userSkills.isNotEmpty) total += 15;
    if (_userPortfolio.isNotEmpty) total += 15;
    if (_userProfileImage != null) total += 15;
    return total;
  }
  
  String _getPageTitle() {
    const titles = [
      'Dashboard',
      'Available Jobs',
      'My Applications',
      'My Jobs',
      'Messages',
      'Reviews',
      'Nearby Clients',
      'Profile',
      'Settings',
    ];
    return titles[_selectedIndex];
  }
  
  void _showLogoutConfirmation() {
    context.showConfirmationModal(
      title: 'Logout',
      message: 'Are you sure you want to logout?',
      confirmText: 'LOGOUT',
      cancelText: 'CANCEL',
      onConfirm: () async {
        // Clear local session immediately
        await ApiService.clearSession();
        
        // Call logout API to invalidate server session
        await ApiService.logout();
        
        // Navigate to home page
        if (mounted) {
          Navigator.pushReplacementNamed(context, '/');
        }
      },
    );
  }
  
  void _showDeleteConfirmation() {
    context.showConfirmationModal(
      title: 'Delete Account',
      message: 'This action cannot be undone. All your data will be permanently removed.',
      confirmText: 'DELETE',
      cancelText: 'CANCEL',
      onConfirm: () {
        // Handle delete
      },
      isDestructive: true,
    );
  }
  
  void _showCompleteConfirmation(Job job) {
    context.showConfirmationModal(
      title: 'Mark Job Complete',
      message: 'Are you sure you want to mark this job as complete?',
      confirmText: 'COMPLETE',
      cancelText: 'CANCEL',
      onConfirm: () {
        setState(() {
          // Update job status
        });
        
        // Show review modal
        Future.delayed(const Duration(milliseconds: 500), () {
          context.showReviewModal(job.id, _currentFundi?.id ?? _currentUser?.id ?? '');
        });
      },
    );
  }
  
  Color _getApplicationStatusColor(ApplicationStatus status) {
    switch (status) {
      case ApplicationStatus.pending:
        return Colors.orange;
      case ApplicationStatus.accepted:
        return Colors.green;
      case ApplicationStatus.rejected:
        return Colors.red;
      case ApplicationStatus.withdrawn:
        return Colors.grey;
    }
  }
  
  String _getApplicationStatusText(ApplicationStatus status) {
    switch (status) {
      case ApplicationStatus.pending:
        return 'Pending';
      case ApplicationStatus.accepted:
        return 'Accepted';
      case ApplicationStatus.rejected:
        return 'Rejected';
      case ApplicationStatus.withdrawn:
        return 'Withdrawn';
    }
  }
  
  Color _getJobStatusColor(JobStatus status) {
    switch (status) {
      case JobStatus.open:
        return Colors.green;
      case JobStatus.inProgress:
        return Colors.blue;
      case JobStatus.completed:
        return Colors.purple;
      case JobStatus.cancelled:
        return Colors.red;
    }
  }
  
  String _getJobStatusText(JobStatus status) {
    switch (status) {
      case JobStatus.open:
        return 'Open';
      case JobStatus.inProgress:
        return 'In Progress';
      case JobStatus.completed:
        return 'Completed';
      case JobStatus.cancelled:
        return 'Cancelled';
    }
  }
}