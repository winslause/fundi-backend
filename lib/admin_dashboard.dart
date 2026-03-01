import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'models.dart';
import 'data.dart';
import 'components.dart';
import 'modals.dart';
import 'auth.dart';
import 'api_service.dart';

class AdminDashboard extends StatefulWidget {
  final User? admin;
  final bool isFromLogin;  // Flag to indicate if user just logged in

  const AdminDashboard({super.key, this.admin, this.isFromLogin = false});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> with TickerProviderStateMixin {
  // Get current user - prefer ApiService.currentUser as it gets updated after profile changes
  User? get _currentUser => ApiService.currentUser ?? widget.admin;

  // Shortcut for accessing user properties - no fallbacks to test data
  String get _userName {
    if (_currentUser == null) return '';
    return _currentUser!.name;
  }
  String get _userEmail {
    if (_currentUser == null) return '';
    return _currentUser!.email;
  }
  String? get _userPhone => _currentUser?.phone;
  String? get _userProfileImage => _currentUser?.profileImage;
  DateTime get _userJoinedAt {
    if (_currentUser == null) return DateTime.now();
    return _currentUser!.joinedAt;
  }
  
  int _selectedIndex = 0;
  bool _isSidebarExpanded = true;
  bool _isMobileMenuOpen = false;
  bool _showNotifications = false;
  bool _isAuthenticated = false;  // Track authentication status
  
  late AnimationController _sidebarController;
  late Animation<double> _sidebarAnimation;
  
  // Data - loaded from API
  List<User> _allUsers = [];
  List<Fundi> _allFundis = [];
  List<Client> _allClients = [];
  List<Job> _allJobs = [];
  List<Fundi> _pendingFundis = [];
  List<AppNotification> _notifications = [];
  List<Category> _categories = [];
  bool _isLoadingData = true;
  String? _dataError;
  
  // Search and filters
  String _searchQuery = '';
  String _userFilter = 'all';
  String _jobFilter = 'all';
  
  // Profile editing
  bool _isEditingProfile = false;
  final _profileFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _departmentController = TextEditingController();
  
  // Password change
  bool _isChangingPassword = false;
  final _passwordFormKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _showCurrentPassword = false;
  bool _showNewPassword = false;
  bool _showConfirmPassword = false;
  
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
    
    // Check session and load data - this will redirect if not authenticated
    _checkSessionAndLoadData();
    
    // Profile controllers will be initialized after session check loads user data
  }
  
  // Initialize profile controllers with user data
  void _initializeProfileControllers() {
    if (_currentUser != null) {
      _nameController.text = _userName;
      _emailController.text = _userEmail;
      _phoneController.text = _userPhone ?? '';
      _departmentController.text = 'Administration';
    }
  }
  
  Future<void> _checkSessionAndLoadData() async {
    // If user was passed (just logged in), use that user directly
    if (widget.admin != null) {
      if (mounted) {
        setState(() {
          _isAuthenticated = true;
        });
        _initializeProfileControllers();
        _loadData();
        return;
      }
    }
    
    // Check if user is already loaded from SharedPreferences (app restart scenario)
    if (ApiService.currentUser != null && ApiService.currentUserRole == UserRole.admin) {
      // First verify session with server before loading data
      final sessionResponse = await ApiService.checkSession();
      
      if (sessionResponse.success && sessionResponse.data?['logged_in'] == true) {
        // Server session is valid
        if (mounted) {
          setState(() {
            _isAuthenticated = true;
          });
          _initializeProfileControllers();
          _loadData();
        }
        return;
      } else {
        // Server session expired - show login
        if (mounted) {
          _showLoginModal();
        }
        return;
      }
    }
    
    // No local user data - try to verify session with server
    final sessionResponse = await ApiService.checkSession();
    
    if (sessionResponse.success && sessionResponse.data?['logged_in'] == true) {
      // User is logged in on server
      if (mounted) {
        setState(() {
          _isAuthenticated = true;
        });
        _loadData();
      }
    } else {
      // No valid session - show login modal
      if (mounted) {
        _showLoginModal();
      }
    }
  }
  
  // Show login modal and wait for login
  void _showLoginModal() {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => const LoginModal(),
    ).then((_) {
      // After modal is closed, check if user is now logged in
      if (ApiService.currentUser != null) {
        setState(() {
          _isAuthenticated = true;
        });
        _loadData();
      } else {
        // Still not logged in - show message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please login to access admin dashboard'),
            backgroundColor: Colors.red,
          ),
        );
      }
    });
  }
  
  void _loadData() async {
    setState(() {
      _isLoadingData = true;
      _dataError = null;
    });
    
    try {
      // Fetch admin dashboard data
      final dashboardResponse = await ApiService.getAdminDashboard();
      
      // Fetch all users
      final usersResponse = await ApiService.getAdminUsers();
      
      // Fetch all jobs
      final jobsResponse = await ApiService.getAdminJobs();
      
      // Fetch categories
      final categoriesResponse = await ApiService.getAdminCategories();
      
      if (mounted) {
        setState(() {
          // Check for API errors and set error message if any failed
          String? errorMsg;
          
          // Parse users - check if response was successful
          if (usersResponse.success && usersResponse.data != null) {
            final usersData = usersResponse.data['users'] as List<dynamic>? ?? [];
            _allUsers = usersData.map((u) => _parseUser(u)).toList();
            
            // Separate by role
            _allFundis = _allUsers.where((u) => u.role == UserRole.fundi).map((u) => _parseFundi(u)).toList();
            _allClients = _allUsers.where((u) => u.role == UserRole.client).map((u) => _parseClient(u)).toList();
            
            // Get pending fundis (not verified)
            _pendingFundis = _allFundis.where((f) => !f.isVerified).toList();
          } else {
            // API returned error - capture the error message
            errorMsg = usersResponse.message.isNotEmpty 
                ? usersResponse.message 
                : 'Failed to load users';
            debugPrint('Users API error: $errorMsg');
          }
          
          // Parse jobs
          if (jobsResponse.success && jobsResponse.data != null) {
            final jobsData = jobsResponse.data['jobs'] as List<dynamic>? ?? [];
            _allJobs = jobsData.map((j) => _parseJob(j)).toList();
          } else if (errorMsg == null) {
            errorMsg = jobsResponse.message.isNotEmpty 
                ? jobsResponse.message 
                : 'Failed to load jobs';
            debugPrint('Jobs API error: $errorMsg');
          }
          
          // Parse categories
          if (categoriesResponse.success && categoriesResponse.data != null) {
            final categoriesData = categoriesResponse.data['categories'] as List<dynamic>? ?? [];
            _categories = categoriesData.map((c) => _parseCategory(c)).toList();
          } else if (errorMsg == null) {
            errorMsg = categoriesResponse.message.isNotEmpty 
                ? categoriesResponse.message 
                : 'Failed to load categories';
            debugPrint('Categories API error: $errorMsg');
          }
          
          // Use dashboard data for notifications/stats
          if (dashboardResponse.success && dashboardResponse.data != null) {
            // Parse notifications if available
            final notificationsData = dashboardResponse.data['notifications'] as List<dynamic>? ?? [];
            _notifications = notificationsData.map((n) => _parseNotification(n)).toList();
          }
          
          // Set error message if any API failed
          if (errorMsg != null) {
            _dataError = errorMsg;
          }
          
          _isLoadingData = false;
          
          // Initialize profile controllers after data is loaded
          _initializeProfileControllers();
          
          // Check if it's an authorization error - user needs to re-login
          if (_dataError != null && (
              _dataError!.toLowerCase().contains('authorization') || 
              _dataError!.toLowerCase().contains('access denied') ||
              _dataError!.toLowerCase().contains('admin'))) {
            // Show login modal for re-authentication
            _showLoginModal();
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _dataError = e.toString();
          _isLoadingData = false;
          // Fall back to empty lists
          _allUsers = [];
          _allFundis = [];
          _allClients = [];
          _allJobs = [];
          _pendingFundis = [];
          _notifications = [];
          _categories = [];
        });
      }
    }
  }
  
  // Parse helpers
  User _parseUser(Map<String, dynamic> json) {
    final role = UserRole.values.firstWhere(
      (r) => r.name == json['role'],
      orElse: () => UserRole.client,
    );
    
    // Handle is_verified which might be int or bool
    bool isVerified = false;
    if (json['is_verified'] != null) {
      if (json['is_verified'] is bool) {
        isVerified = json['is_verified'];
      } else if (json['is_verified'] is int) {
        isVerified = json['is_verified'] == 1;
      } else if (json['is_verified'] is String) {
        isVerified = json['is_verified'] == '1' || json['is_verified'].toLowerCase() == 'true';
      }
    }
    
    // Handle rating which might be String, double, int, or null
    double rating = 0.0;
    if (json['rating'] != null) {
      if (json['rating'] is double) {
        rating = json['rating'];
      } else if (json['rating'] is int) {
        rating = (json['rating'] as int).toDouble();
      } else if (json['rating'] is String) {
        rating = double.tryParse(json['rating']) ?? 0.0;
      }
    }
    
    // Handle review_count which might be String, int, or null
    int reviewCount = 0;
    if (json['review_count'] != null) {
      if (json['review_count'] is int) {
        reviewCount = json['review_count'];
      } else if (json['review_count'] is double) {
        reviewCount = (json['review_count'] as double).toInt();
      } else if (json['review_count'] is String) {
        // Try to parse as double first, then convert to int
        final parsed = double.tryParse(json['review_count']);
        if (parsed != null) {
          reviewCount = parsed.toInt();
        } else {
          // Try parsing as int directly
          reviewCount = int.tryParse(json['review_count']) ?? 0;
        }
      }
    }
    
    return User(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      role: role,
      profileImage: json['profile_image'],
      location: json['location'],
      joinedAt: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isVerified: isVerified,
      rating: rating,
      reviewCount: reviewCount,
    );
  }
  
  Fundi _parseFundi(User user) {
    return Fundi(
      id: user.id,
      name: user.name,
      email: user.email,
      phone: user.phone,
      profileImage: user.profileImage,
      location: user.location,
      joinedAt: user.joinedAt,
      isVerified: user.isVerified,
      rating: user.rating,
      reviewCount: user.reviewCount,
      title: '',
      bio: '',
      skills: [],
      hourlyRate: 0,
      jobsCompleted: 0,
    );
  }
  
  Client _parseClient(User user) {
    return Client(
      id: user.id,
      name: user.name,
      email: user.email,
      phone: user.phone,
      profileImage: user.profileImage,
      location: user.location,
      joinedAt: user.joinedAt,
      isVerified: user.isVerified,
      rating: user.rating,
      reviewCount: user.reviewCount,
    );
  }
  
  Job _parseJob(Map<String, dynamic> json) {
    JobStatus status;
    switch (json['status']) {
      case 'open':
        status = JobStatus.open;
        break;
      case 'in_progress':
        status = JobStatus.inProgress;
        break;
      case 'completed':
        status = JobStatus.completed;
        break;
      case 'cancelled':
        status = JobStatus.cancelled;
        break;
      default:
        status = JobStatus.open;
    }
    
    // Handle budget which might be String, double, int, or null
    double budget = 0.0;
    if (json['budget'] != null) {
      if (json['budget'] is double) {
        budget = json['budget'];
      } else if (json['budget'] is int) {
        budget = (json['budget'] as int).toDouble();
      } else if (json['budget'] is String) {
        budget = double.tryParse(json['budget']) ?? 0.0;
      }
    }
    
    return Job(
      id: json['unique_id'] ?? json['id']?.toString() ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      clientId: json['client_id']?.toString() ?? '',
      budget: budget,
      location: json['location'] ?? '',
      postedAt: json['posted_at'] != null 
          ? DateTime.tryParse(json['posted_at']) ?? DateTime.now()
          : DateTime.now(),
      deadline: json['deadline'] != null 
          ? DateTime.tryParse(json['deadline']) 
          : null,
      status: status,
      requiredSkills: List<String>.from(json['required_skills'] ?? []),
      attachments: List<String>.from(json['attachments'] ?? []),
      isFeatured: json['is_featured'] ?? false,
      applicationsCount: json['applications_count'] ?? 0,
    );
  }
  
  Category _parseCategory(Map<String, dynamic> json) {
    return Category(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      icon: json['icon'] ?? '🔧',
      color: Colors.blue,
      jobCount: json['job_count'] ?? 0,
      fundiCount: json['fundi_count'] ?? 0,
    );
  }
  
  AppNotification _parseNotification(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      title: json['title'] ?? '',
      body: json['body'] ?? '',
      timestamp: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
          : DateTime.now(),
      isRead: json['is_read'] ?? false,
      actionId: json['action_id']?.toString(),
      actionType: json['action_type'],
    );
  }
  
  String _formatCurrency(double amount) {
    final formatter = NumberFormat.currency(symbol: 'KSh ', decimalDigits: 0);
    return formatter.format(amount);
  }
  
  @override
  void dispose() {
    _sidebarController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _departmentController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Show loading screen while checking authentication
    if (!_isAuthenticated && _isLoadingData) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                color: Color(0xFFB87333),
              ),
              const SizedBox(height: 16),
              Text(
                'Verifying authentication...',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }
    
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
    // Get status bar height for proper spacing on mobile
    final statusBarHeight = MediaQuery.of(context).padding.top;
    
    return Container(
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A1A1A),
            Color(0xFF2A2A2A),
            Color(0xFF1A1A1A),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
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
                      colors: [Color(0xFFB87333), Color(0xFF8B4513)],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.admin_panel_settings,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                if (_isSidebarExpanded) ...[
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'ADMIN\nPANEL',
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
          
          // Menu Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 20),
              children: [
                _buildSidebarItem(
                  index: 0,
                  icon: Icons.dashboard,
                  label: 'Dashboard',
                ),
                _buildSidebarItem(
                  index: 1,
                  icon: Icons.people,
                  label: 'User Management',
                  badge: _pendingFundis.length,
                ),
                _buildSidebarItem(
                  index: 2,
                  icon: Icons.work,
                  label: 'Job Management',
                  badge: _allJobs.length,
                ),
                _buildSidebarItem(
                  index: 3,
                  icon: Icons.pending_actions,
                  label: 'Fundi Approval',
                  badge: _pendingFundis.length,
                ),
                _buildSidebarItem(
                  index: 4,
                  icon: Icons.star,
                  label: 'Featured Content',
                ),
                _buildSidebarItem(
                  index: 5,
                  icon: Icons.category,
                  label: 'Categories',
                ),
                _buildSidebarItem(
                  index: 6,
                  icon: Icons.analytics,
                  label: 'Analytics',
                ),
                _buildSidebarItem(
                  index: 7,
                  icon: Icons.person,
                  label: 'Profile',
                ),
                _buildSidebarItem(
                  index: 8,
                  icon: Icons.settings,
                  label: 'Settings',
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
  }) {
    bool isSelected = _selectedIndex == index;
    
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedIndex = index;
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
          
          // Search bar (desktop only)
          if (!isMobile)
            Container(
              width: 300,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search users, jobs...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value.toLowerCase();
                  });
                },
              ),
            ),
          
          const SizedBox(width: 16),
          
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
          
          // Admin avatar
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
    // Reset user filter when entering user management
    if (_selectedIndex == 1 && _userFilter != 'all' && _userFilter.isNotEmpty) {
      // Don't reset here, let user keep their filter selection
    }
    
    switch (_selectedIndex) {
      case 0:
        return _buildDashboard(isMobile, isTablet);
      case 1:
        return _buildUserManagement(isMobile, isTablet);
      case 2:
        return _buildJobManagement(isMobile, isTablet);
      case 3:
        return _buildFundiApproval(isMobile);
      case 4:
        return _buildFeaturedContent(isMobile);
      case 5:
        return _buildCategoryManagement(isMobile);
      case 6:
        return _buildAnalytics(isMobile, isTablet);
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
    int totalUsers = _allUsers.length;
    int totalFundis = _allFundis.length;
    int totalClients = _allClients.length;
    int totalJobs = _allJobs.length;
    int activeJobs = _allJobs.where((j) => j.status == JobStatus.inProgress).length;
    int completedJobs = _allJobs.where((j) => j.status == JobStatus.completed).length;
    double totalRevenue = _allJobs
        .where((j) => j.status == JobStatus.completed)
        .fold(0, (sum, job) => sum + job.budget);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome message
          Text(
            'Welcome back, $_userName!',
            style: TextStyle(
              fontSize: isMobile ? 18 : 24,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Here\'s what\'s happening on your platform',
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
                title: 'Total Users',
                value: totalUsers.toString(),
                icon: Icons.people,
                color: Colors.blue,
                change: 12.5,
                isPositive: true,
              ),
              StatsCard(
                title: 'Total Fundis',
                value: totalFundis.toString(),
                icon: Icons.build,
                color: const Color(0xFFB87333),
                change: 8.3,
                isPositive: true,
              ),
              StatsCard(
                title: 'Total Clients',
                value: totalClients.toString(),
                icon: Icons.person,
                color: Colors.green,
                change: 15.2,
                isPositive: true,
              ),
              StatsCard(
                title: 'Total Jobs',
                value: totalJobs.toString(),
                icon: Icons.work,
                color: Colors.purple,
                change: 5.7,
                isPositive: true,
              ),
              StatsCard(
                title: 'Active Jobs',
                value: activeJobs.toString(),
                icon: Icons.trending_up,
                color: Colors.orange,
              ),
              StatsCard(
                title: 'Completed',
                value: completedJobs.toString(),
                icon: Icons.check_circle,
                color: Colors.teal,
              ),
              StatsCard(
                title: 'Pending Fundis',
                value: _pendingFundis.length.toString(),
                icon: Icons.pending_actions,
                color: Colors.red,
              ),
              StatsCard(
                title: 'Revenue',
                value: _formatCurrency(totalRevenue),
                icon: Icons.attach_money,
                color: Colors.indigo,
                change: 22.8,
                isPositive: true,
              ),
            ],
          ),
          
          SizedBox(height: isMobile ? 16 : 24),
          
          // Recent Activity
          Row(
            children: [
              Text(
                'Recent Activity',
                style: TextStyle(
                  fontSize: isMobile ? 14 : 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2C2C2C),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {},
                child: const Text('View All'),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 10 : 16),
          
          Container(
            padding: EdgeInsets.all(isMobile ? 12 : 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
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
                _buildActivityItem(
                  'New fundi registered',
                  'James Odhiambo just joined as an Electrician',
                  '5 min ago',
                  Icons.person_add,
                  isMobile,
                ),
                const Divider(),
                _buildActivityItem(
                  'Job posted',
                  'New plumbing job in Kilimani',
                  '15 min ago',
                  Icons.work,
                  isMobile,
                ),
                const Divider(),
                _buildActivityItem(
                  'Application received',
                  'David Kamau applied for a plumbing job',
                  '1 hour ago',
                  Icons.assignment,
                  isMobile,
                ),
                const Divider(),
                _buildActivityItem(
                  'Job completed',
                  'Electrical job in Westlands marked completed',
                  '2 hours ago',
                  Icons.check_circle,
                  isMobile,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildActivityItem(String title, String subtitle, String time, IconData icon, [bool isMobile = false]) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(isMobile ? 6 : 8),
          decoration: BoxDecoration(
            color: const Color(0xFFB87333).withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xFFB87333), size: isMobile ? 14 : 16),
        ),
        SizedBox(width: isMobile ? 8 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: isMobile ? 12 : 14,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF2C2C2C),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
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
        SizedBox(width: 4),
        Text(
          time,
          style: TextStyle(
            fontSize: isMobile ? 9 : 11,
            color: Colors.grey.shade400,
          ),
        ),
      ],
    );
  }
  
  // ==================== USER MANAGEMENT ====================
  
  Widget _buildUserManagement(bool isMobile, bool isTablet) {
    // Show loading indicator while data is loading
    if (_isLoadingData) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFFB87333),
        ),
      );
    }
    
    // Show error message if there's a data error
    if (_dataError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              'Error loading users',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _dataError!,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade500,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadData,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    
    // Ensure default filter is 'all' and search is empty
    final effectiveFilter = _userFilter.isEmpty ? 'all' : _userFilter;
    
    // Debug: Print all users with detailed info
    debugPrint('===== USER MANAGEMENT DEBUG =====');
    debugPrint('Total users in _allUsers: ${_allUsers.length}');
    debugPrint('Current filter: $_userFilter');
    debugPrint('Effective filter: $effectiveFilter');
    debugPrint('Search query: "$_searchQuery"');
    for (var user in _allUsers) {
      debugPrint('  User: ${user.name}, role: ${user.role.name}, email: ${user.email}');
    }
    
    // Filter users - exclude admin users from the list
    List<User> filteredUsers = _allUsers.where((user) {
      // Exclude admin users - they should not be shown in user management
      // Only show fundis and clients
      if (user.role == UserRole.admin) {
        debugPrint('  Excluding admin: ${user.name}');
        return false;
      }
      
      // Check search query
      bool matchesSearch = _searchQuery.isEmpty ||
          user.name.toLowerCase().contains(_searchQuery) ||
          user.email.toLowerCase().contains(_searchQuery) ||
          user.phone.toLowerCase().contains(_searchQuery);
      
      // Check role filter - show all if filter is 'all'
      bool matchesFilter = true;
      if (effectiveFilter == 'fundis') {
        matchesFilter = user.role == UserRole.fundi;
      } else if (effectiveFilter == 'clients') {
        matchesFilter = user.role == UserRole.client;
      }
      
      debugPrint('  User ${user.name}: matchesSearch=$matchesSearch, matchesFilter=$matchesFilter');
      
      return matchesSearch && matchesFilter;
    }).toList();
    
    debugPrint('Filtered users count: ${filteredUsers.length}');
    debugPrint('===============================');

    return Column(
      children: [
        // Filters
        Container(
          padding: EdgeInsets.all(isMobile ? 16 : 24),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text(
                  'Filter:',
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const SizedBox(width: 16),
                _buildFilterChip('All', _userFilter == 'all', () {
                  setState(() => _userFilter = 'all');
                }),
                _buildFilterChip('Fundis', _userFilter == 'fundis', () {
                  setState(() => _userFilter = 'fundis');
                }),
                _buildFilterChip('Clients', _userFilter == 'clients', () {
                  setState(() => _userFilter = 'clients');
                }),
                _buildFilterChip('Admins', _userFilter == 'admin', () {
                  setState(() => _userFilter = 'admin');
                }),
              ],
            ),
          ),
        ),
        
        // Debug info
        Padding(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
          child: Text(
            'Total users loaded: ${_allUsers.length}, Filter: $_userFilter',
            style: TextStyle(fontSize: 10, color: Colors.grey.shade400),
          ),
        ),
        const SizedBox(height: 8),
        
        // Users table/list
        Expanded(
          child: filteredUsers.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.people_outline,
                        size: 64,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No users found',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Debug info visible in UI
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Debug Info:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Total users: ${_allUsers.length}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                            Text(
                              'Filter: $_userFilter',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                            Text(
                              'Search: "$_searchQuery"',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                            if (_allUsers.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'User Roles:',
                                style: TextStyle(
                                  fontSize: 11, 
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              ..._allUsers.take(5).map((u) => Text(
                                '  ${u.name}: ${u.role.name}',
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                              )),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.all(isMobile ? 16 : 24),
                  itemCount: filteredUsers.length,
                  itemBuilder: (context, index) {
                    final user = filteredUsers[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ListTile(
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 12 : 16,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          radius: isMobile ? 24 : 28,
                          backgroundImage: user.profileImage != null
                              ? CachedNetworkImageProvider(user.profileImage!)
                              : null,
                          backgroundColor: const Color(0xFFB87333).withOpacity(0.1),
                          child: user.profileImage == null
                              ? Text(
                                  user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                                  style: const TextStyle(
                                    color: Color(0xFFB87333),
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : null,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                user.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2C2C2C),
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            RoleBadge(role: user.role),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.email, size: 12, color: Colors.grey.shade500),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    user.email,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(Icons.phone, size: 12, color: Colors.grey.shade500),
                                const SizedBox(width: 4),
                                Text(
                                  user.phone.isNotEmpty ? user.phone : 'No phone',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: user.phone.isNotEmpty ? Colors.grey.shade600 : Colors.grey.shade400,
                                  ),
                                ),
                                if (user.isVerified) ...[
                                  const SizedBox(width: 12),
                                  const Icon(Icons.verified, color: Colors.green, size: 14),
                                  const SizedBox(width: 2),
                                  Text(
                                    'Verified',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.green.shade600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Message button
                            IconButton(
                              icon: const Icon(Icons.message, color: Color(0xFFB87333)),
                              onPressed: () => _showMessageModal(user),
                              tooltip: 'Send Message',
                            ),
                            // Delete button
                            IconButton(
                              icon: Icon(Icons.delete_outline, color: Colors.red.shade400),
                              onPressed: () => _showDeleteUserConfirmation(user),
                              tooltip: 'Delete User',
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
  
  // ==================== JOB MANAGEMENT ====================
  
  Widget _buildJobManagement(bool isMobile, bool isTablet) {
    // Filter jobs
    List<Job> filteredJobs = _allJobs.where((job) {
      bool matchesSearch = _searchQuery.isEmpty ||
          job.title.toLowerCase().contains(_searchQuery);
      
      bool matchesFilter = _jobFilter == 'all' ||
          (_jobFilter == 'open' && job.status == JobStatus.open) ||
          (_jobFilter == 'inprogress' && job.status == JobStatus.inProgress) ||
          (_jobFilter == 'completed' && job.status == JobStatus.completed);
      
      return matchesSearch && matchesFilter;
    }).toList();

    return Column(
      children: [
        // Filters
        Container(
          padding: EdgeInsets.all(isMobile ? 16 : 24),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text(
                  'Filter:',
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const SizedBox(width: 16),
                _buildFilterChip('All', _jobFilter == 'all', () {
                  setState(() => _jobFilter = 'all');
                }),
                _buildFilterChip('Open', _jobFilter == 'open', () {
                  setState(() => _jobFilter = 'open');
                }),
                _buildFilterChip('In Progress', _jobFilter == 'inprogress', () {
                  setState(() => _jobFilter = 'inprogress');
                }),
                _buildFilterChip('Completed', _jobFilter == 'completed', () {
                  setState(() => _jobFilter = 'completed');
                }),
              ],
            ),
          ),
        ),
        
        // Jobs grid
        Expanded(
          child: GridView.builder(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isMobile ? 1 : (isTablet ? 2 : 3),
              childAspectRatio: 1.3,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
            ),
            itemCount: filteredJobs.length,
            itemBuilder: (context, index) {
              return JobCard(
                job: filteredJobs[index],
                onTap: () => _showJobDetails(filteredJobs[index]),
              );
            },
          ),
        ),
      ],
    );
  }
  
  // ==================== FUNDI APPROVAL ====================
  
  Widget _buildFundiApproval(bool isMobile) {
    if (_pendingFundis.isEmpty) {
      return _buildEmptyState(
        icon: Icons.check_circle,
        title: 'No Pending Approvals',
        message: 'All fundis have been verified',
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      itemCount: _pendingFundis.length,
      itemBuilder: (context, index) {
        final fundi = _pendingFundis[index];
        return Container(
          margin: EdgeInsets.only(bottom: isMobile ? 12 : 16),
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: isMobile ? 24 : 30,
                    backgroundImage: fundi.profileImage != null
                        ? CachedNetworkImageProvider(fundi.profileImage!)
                        : null,
                    child: fundi.profileImage == null
                        ? Text(fundi.name[0], style: TextStyle(fontSize: isMobile ? 16 : 20))
                        : null,
                  ),
                  SizedBox(width: isMobile ? 10 : 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fundi.name,
                          style: TextStyle(
                            fontSize: isMobile ? 14 : 16,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF2C2C2C),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: isMobile ? 2 : 4),
                        Text(
                          fundi.title,
                          style: TextStyle(
                            fontSize: isMobile ? 11 : 13,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: isMobile ? 4 : 4),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: fundi.skills.take(isMobile ? 2 : 3).map((skill) {
                            return Container(
                              padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                skill,
                                style: TextStyle(
                                  fontSize: isMobile ? 8 : 10,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              
              SizedBox(height: isMobile ? 10 : 16),
              
              // Documents
              Container(
                padding: EdgeInsets.all(isMobile ? 8 : 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Documents:',
                      style: TextStyle(
                        fontSize: isMobile ? 10 : 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF2C2C2C),
                      ),
                    ),
                    SizedBox(height: isMobile ? 6 : 8),
                    Row(
                      children: [
                        Expanded(child: _buildDocumentTile('ID Card', Icons.badge, isMobile)),
                        SizedBox(width: isMobile ? 6 : 12),
                        Expanded(child: _buildDocumentTile('Certificate', Icons.card_membership, isMobile)),
                        SizedBox(width: isMobile ? 6 : 12),
                        Expanded(child: _buildDocumentTile('License', Icons.verified, isMobile)),
                      ],
                    ),
                  ],
                ),
              ),
              
              SizedBox(height: isMobile ? 10 : 16),
              
              // Actions - Wrap on mobile
              if (isMobile)
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: PrimaryButton(
                            text: 'Approve',
                            onPressed: () {
                              _showApproveConfirmation(fundi);
                            },
                            icon: Icons.check,
                            height: 36,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlineButton(
                            text: 'Reject',
                            onPressed: () {
                              _showRejectConfirmation(fundi);
                            },
                            icon: Icons.close,
                            height: 36,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlineButton(
                        text: 'View Profile',
                        onPressed: () {
                          context.showFundiProfile(fundi);
                        },
                        icon: Icons.person,
                        height: 36,
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlineButton(
                        text: 'View Profile',
                        onPressed: () {
                          context.showFundiProfile(fundi);
                        },
                        icon: Icons.person,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PrimaryButton(
                        text: 'Approve',
                        onPressed: () {
                          _showApproveConfirmation(fundi);
                        },
                        icon: Icons.check,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlineButton(
                        text: 'Reject',
                        onPressed: () {
                          _showRejectConfirmation(fundi);
                        },
                        icon: Icons.close,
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
  
  Widget _buildDocumentTile(String label, IconData icon, [bool isMobile = false]) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: isMobile ? 6 : 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFFB87333), size: isMobile ? 16 : 20),
          SizedBox(height: isMobile ? 2 : 4),
          Text(
            label,
            style: TextStyle(
              fontSize: isMobile ? 8 : 10,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
  
  // ==================== FEATURED CONTENT ====================
  
  Widget _buildFeaturedContent(bool isMobile) {
    // Filter featured from API data
    List<Fundi> featuredFundis = _allFundis.where((f) => f.isVerified).take(6).toList();
    List<Job> featuredJobs = _allJobs.where((j) => j.isFeatured).toList();

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Featured Fundis
          const Text(
            'Featured Fundis',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 16),
          
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isMobile ? 1 : 3,
              childAspectRatio: 1.2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
            ),
            itemCount: featuredFundis.length + 1, // +1 for add button
            itemBuilder: (context, index) {
              if (index == featuredFundis.length) {
                return _buildAddFeaturedCard(
                  'Add Featured Fundi',
                  Icons.person_add,
                  () {
                    // Show fundi selection modal
                  },
                );
              }
              return _buildFeaturedFundiCard(featuredFundis[index]);
            },
          ),
          
          const SizedBox(height: 24),
          
          // Featured Jobs
          const Text(
            'Featured Jobs',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 16),
          
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isMobile ? 1 : 3,
              childAspectRatio: 1.2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
            ),
            itemCount: featuredJobs.length + 1, // +1 for add button
            itemBuilder: (context, index) {
              if (index == featuredJobs.length) {
                return _buildAddFeaturedCard(
                  'Add Featured Job',
                  Icons.add_circle_outline,
                  () {
                    // Show job selection modal
                  },
                );
              }
              return _buildFeaturedJobCard(featuredJobs[index]);
            },
          ),
        ],
      ),
    );
  }
  
  Widget _buildFeaturedFundiCard(Fundi fundi) {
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
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                child: CachedNetworkImage(
                  imageUrl: fundi.profileImage ?? 'https://randomuser.me/api/portraits/men/1.jpg',
                  height: 100,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 100,
                    color: Colors.grey.shade200,
                    child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 100,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.person, color: Colors.grey),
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
                      fundi.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2C2C2C),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      fundi.title,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Remove button
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: () {
                  _showRemoveFeaturedConfirmation('fundi', fundi.name);
                },
              ),
            ),
          ),
          // Featured badge
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFB87333),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'FEATURED',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildFeaturedJobCard(Job job) {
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
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(
                  job.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatCurrency(job.budget),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFB87333),
                      ),
                    ),
                    Text(
                      job.location,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Remove button
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: () {
                  _showRemoveFeaturedConfirmation('job', job.title);
                },
              ),
            ),
          ),
          // Featured badge
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFB87333),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'FEATURED',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildAddFeaturedCard(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.grey.shade400, size: 32),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
  
  // ==================== CATEGORY MANAGEMENT ====================
  
  Widget _buildCategoryManagement(bool isMobile) {
    if (_isLoadingData) {
      return const Center(child: CircularProgressIndicator());
    }
    
    if (_categories.isEmpty) {
      return _buildEmptyState(
        icon: Icons.category,
        title: 'No Categories',
        message: 'Add categories to organize fundis and jobs',
        buttonText: 'Add Category',
        onPressed: () => _showAddCategoryModal(),
      );
    }
    
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        children: [
          // Add category button
          Container(
            margin: const EdgeInsets.only(bottom: 20),
            child: Row(
              children: [
                const Text(
                  'Categories',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const Spacer(),
                PrimaryButton(
                  text: 'Add Category',
                  onPressed: () {
                    _showAddCategoryModal();
                  },
                  icon: Icons.add,
                  height: 40,
                ),
              ],
            ),
          ),
          
          // Categories list
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _categories.length,
            itemBuilder: (context, index) {
              final category = _categories[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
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
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: category.color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      category.icon,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  title: Text(
                    category.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C2C2C),
                    ),
                  ),
                  subtitle: Text('${category.jobCount} jobs • ${category.fundiCount} fundis'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Color(0xFFB87333)),
                        onPressed: () {
                          _showEditCategoryModal(category);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () {
                          _showDeleteCategoryConfirmation(category);
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
  
  // ==================== ANALYTICS ====================
  
  Widget _buildAnalytics(bool isMobile, bool isTablet) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Platform Analytics',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Detailed insights about your platform',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Charts placeholder
          Container(
            height: 300,
            padding: const EdgeInsets.all(20),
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
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.show_chart,
                  size: 60,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 16),
                Text(
                  'Analytics Dashboard',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'User growth, job trends, and revenue charts will be displayed here',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade400,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Top categories
          const Text(
            'Top Categories',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 16),
          
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: isMobile ? 1 : (isTablet ? 2 : 3),
            childAspectRatio: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: _categories.take(6).map((category) {
              return Container(
                padding: const EdgeInsets.all(12),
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
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: category.color.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Text(category.icon, style: const TextStyle(fontSize: 16)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            category.name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF2C2C2C),
                            ),
                          ),
                          Text(
                            '${category.jobCount} jobs',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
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
            // Header
            Row(
              children: [
                const Text(
                  'Admin Profile',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const Spacer(),
                if (!_isEditingProfile && !_isChangingPassword)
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
              ],
            ),
            
            const SizedBox(height: 24),
            
            // Profile content
            if (!_isEditingProfile && !_isChangingPassword)
              _buildProfileView()
            else if (_isEditingProfile)
              _buildProfileEdit()
            else
              _buildPasswordChange(),
            
            const SizedBox(height: 24),
            
            // Change password button (when not editing)
            if (!_isEditingProfile && !_isChangingPassword)
              Center(
                child: OutlineButton(
                  text: 'Change Password',
                  onPressed: () {
                    setState(() {
                      _isChangingPassword = true;
                    });
                  },
                  icon: Icons.lock,
                  width: 200,
                ),
              ),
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
                  radius: 50,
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
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.purple,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.admin_panel_settings,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Info rows
          _buildInfoRow(Icons.person, 'Full Name', _userName),
          _buildInfoRow(Icons.email, 'Email', _userEmail),
          _buildInfoRow(Icons.phone, 'Phone', _userPhone ?? ''),
          _buildInfoRow(Icons.business, 'Department', 'Administration'),
          _buildInfoRow(Icons.calendar_today, 'Joined', 
              '${_userJoinedAt.day}/${_userJoinedAt.month}/${_userJoinedAt.year}'),
          _buildInfoRow(Icons.security, 'Permissions', 'All'),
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
                    radius: 50,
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
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB87333),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 16,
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
              controller: _emailController,
              label: 'Email',
              prefixIcon: Icons.email,
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your email';
                }
                if (!value.contains('@')) {
                  return 'Invalid email';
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
              controller: _departmentController,
              label: 'Department',
              prefixIcon: Icons.business,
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
                        _emailController.text = _userEmail;
                        _phoneController.text = _userPhone ?? '';
                        _departmentController.text = 'Administration';
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    text: 'Save Changes',
                    onPressed: () async {
                      if (_profileFormKey.currentState!.validate()) {
                        // Call API to update profile - email is used as session identifier
                        final response = await ApiService.updateProfile(
                          email: _emailController.text,
                          name: _nameController.text,
                          phone: _phoneController.text,
                          location: null,
                        );
                        
                        if (response.success) {
                          // Reinitialize profile controllers with updated data
                          _initializeProfileControllers();
                          
                          setState(() {
                            _isEditingProfile = false;
                          });
                          
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Profile updated successfully'),
                              backgroundColor: Color(0xFFB87333),
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to update profile: ${response.message}'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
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
  
  Widget _buildPasswordChange() {
    return Form(
      key: _passwordFormKey,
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Change Password',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C2C2C),
              ),
            ),
            const SizedBox(height: 20),
            
            // Current Password
            TextFormField(
              controller: _currentPasswordController,
              obscureText: !_showCurrentPassword,
              decoration: InputDecoration(
                labelText: 'Current Password',
                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFFB87333)),
                suffixIcon: IconButton(
                  icon: Icon(
                    _showCurrentPassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _showCurrentPassword = !_showCurrentPassword;
                    });
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter current password';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 16),
            
            // New Password
            TextFormField(
              controller: _newPasswordController,
              obscureText: !_showNewPassword,
              decoration: InputDecoration(
                labelText: 'New Password',
                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFFB87333)),
                suffixIcon: IconButton(
                  icon: Icon(
                    _showNewPassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _showNewPassword = !_showNewPassword;
                    });
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter new password';
                }
                if (value.length < 6) {
                  return 'Password must be at least 6 characters';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 16),
            
            // Confirm Password
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: !_showConfirmPassword,
              decoration: InputDecoration(
                labelText: 'Confirm New Password',
                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFFB87333)),
                suffixIcon: IconButton(
                  icon: Icon(
                    _showConfirmPassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _showConfirmPassword = !_showConfirmPassword;
                    });
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please confirm new password';
                }
                if (value != _newPasswordController.text) {
                  return 'Passwords do not match';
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
                        _isChangingPassword = false;
                        _currentPasswordController.clear();
                        _newPasswordController.clear();
                        _confirmPasswordController.clear();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    text: 'Update Password',
                    onPressed: () {
                      if (_passwordFormKey.currentState!.validate()) {
                        // Simulate password change
                        setState(() {
                          _isChangingPassword = false;
                        });
                        
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Password updated successfully'),
                            backgroundColor: Color(0xFFB87333),
                          ),
                        );
                        
                        // Clear fields
                        _currentPasswordController.clear();
                        _newPasswordController.clear();
                        _confirmPasswordController.clear();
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
              'Configure platform settings',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Platform Settings
            _buildSettingsSection(
              'Platform Settings',
              [
                _buildSettingSwitch(
                  'Maintenance Mode',
                  'Put platform under maintenance',
                  false,
                ),
                _buildSettingSwitch(
                  'New Registrations',
                  'Allow new users to register',
                  true,
                ),
                _buildSettingSwitch(
                  'Auto-verify Fundis',
                  'Automatically verify new fundis',
                  false,
                ),
                ListTile(
                  leading: const Icon(Icons.attach_money, color: Color(0xFFB87333)),
                  title: const Text('Commission Rate'),
                  subtitle: const Text('Platform fee percentage'),
                  trailing: const Text('10%', style: TextStyle(fontWeight: FontWeight.bold)),
                  onTap: () {
                    // Show commission edit
                  },
                ),
              ],
            ),
            
            const SizedBox(height: 24),
            
            // Notification Settings
            _buildSettingsSection(
              'Notifications',
              [
                _buildSettingSwitch(
                  'Email Notifications',
                  'Receive system alerts via email',
                  true,
                ),
                _buildSettingSwitch(
                  'New User Alerts',
                  'Get notified when new users register',
                  true,
                ),
                _buildSettingSwitch(
                  'Job Reports',
                  'Receive daily job reports',
                  false,
                ),
              ],
            ),
            
            const SizedBox(height: 24),
            
            // Security Settings
            _buildSettingsSection(
              'Security',
              [
                _buildSettingSwitch(
                  'Two-Factor Auth',
                  'Require 2FA for admin accounts',
                  true,
                ),
                _buildSettingSwitch(
                  'Login Alerts',
                  'Email on new admin logins',
                  true,
                ),
                ListTile(
                  leading: const Icon(Icons.timer, color: Color(0xFFB87333)),
                  title: const Text('Session Timeout'),
                  subtitle: const Text('Auto logout after inactivity'),
                  trailing: const Text('30 min', style: TextStyle(fontWeight: FontWeight.bold)),
                  onTap: () {
                    // Show timeout options
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  // ==================== HELPER WIDGETS ====================
  
  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => onTap(),
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFFB87333).withOpacity(0.2),
        checkmarkColor: const Color(0xFFB87333),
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
  
  String _getPageTitle() {
    const titles = [
      'Dashboard',
      'User Management',
      'Job Management',
      'Fundi Approval',
      'Featured Content',
      'Categories',
      'Analytics',
      'Profile',
      'Settings',
    ];
    return titles[_selectedIndex];
  }
  
  void _showJobDetails(Job job) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => JobDetailsModal(job: job),
    );
  }
  
  void _showAddCategoryModal() {
    final nameController = TextEditingController();
    final iconController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Category'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Category Name',
                hintText: 'e.g., Plumbing',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: iconController,
              decoration: const InputDecoration(
                labelText: 'Icon',
                hintText: 'Enter emoji (e.g., 🔧)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            text: 'Add',
            onPressed: () async {
              if (nameController.text.isEmpty) return;
              
              Navigator.pop(context);
              
              // Call API to create category
              final response = await ApiService.createCategory(
                name: nameController.text,
                description: '',
                icon: iconController.text.isNotEmpty ? iconController.text : '🔧',
              );
              
              if (response.success) {
                _loadData();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Category added successfully'),
                    backgroundColor: Color(0xFFB87333),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Failed to add category: ${response.message}'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            height: 40,
          ),
        ],
      ),
    );
  }
  
  void _showEditCategoryModal(Category category) {
    final nameController = TextEditingController(text: category.name);
    final iconController = TextEditingController(text: category.icon);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Category'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Category Name',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: iconController,
              decoration: const InputDecoration(
                labelText: 'Icon',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            text: 'Save',
            onPressed: () async {
              if (nameController.text.isEmpty) return;
              
              Navigator.pop(context);
              
              // Call API to update category
              final response = await ApiService.updateCategory(
                categoryId: category.id,
                name: nameController.text,
                description: '',
                icon: iconController.text.isNotEmpty ? iconController.text : '🔧',
              );
              
              if (response.success) {
                _loadData();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Category updated successfully'),
                    backgroundColor: Color(0xFFB87333),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Failed to update: ${response.message}'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            height: 40,
          ),
        ],
      ),
    );
  }
  
  void _showDeleteCategoryConfirmation(Category category) {
    context.showConfirmationModal(
      title: 'Delete Category',
      message: 'Are you sure you want to delete ${category.name}? This action cannot be undone.',
      confirmText: 'DELETE',
      cancelText: 'CANCEL',
      onConfirm: () async {
        // Call API to delete category
        final response = await ApiService.deleteCategory(category.id);
        
        if (response.success) {
          setState(() {
            _categories.remove(category);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${category.name} deleted successfully'),
              backgroundColor: const Color(0xFFB87333),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete: ${response.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      isDestructive: true,
    );
  }
  
  void _showApproveConfirmation(Fundi fundi) {
    context.showConfirmationModal(
      title: 'Approve Fundi',
      message: 'Are you sure you want to approve ${fundi.name}?',
      confirmText: 'APPROVE',
      cancelText: 'CANCEL',
      onConfirm: () async {
        // Call API to approve fundi
        final response = await ApiService.updateUserStatus(userId: fundi.id, status: 'verified');
        
        if (response.success) {
          setState(() {
            _pendingFundis.remove(fundi);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${fundi.name} has been approved'),
              backgroundColor: const Color(0xFFB87333),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to approve: ${response.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }
  
  void _showRejectConfirmation(Fundi fundi) {
    context.showConfirmationModal(
      title: 'Reject Fundi',
      message: 'Are you sure you want to reject ${fundi.name}?',
      confirmText: 'REJECT',
      cancelText: 'CANCEL',
      onConfirm: () async {
        // Call API to reject fundi
        final response = await ApiService.updateUserStatus(userId: fundi.id, status: 'rejected');
        
        if (response.success) {
          setState(() {
            _pendingFundis.remove(fundi);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${fundi.name} has been rejected'),
              backgroundColor: Colors.red,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to reject: ${response.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      isDestructive: true,
    );
  }
  
  void _showRemoveFeaturedConfirmation(String type, String name) {
    context.showConfirmationModal(
      title: 'Remove Featured',
      message: 'Are you sure you want to remove this $type from featured?',
      confirmText: 'REMOVE',
      cancelText: 'CANCEL',
      onConfirm: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$name removed from featured'),
            backgroundColor: const Color(0xFFB87333),
          ),
        );
      },
    );
  }
  
  void _showSuspendConfirmation(User user) {
    context.showConfirmationModal(
      title: 'Suspend User',
      message: 'Are you sure you want to suspend ${user.name}?',
      confirmText: 'SUSPEND',
      cancelText: 'CANCEL',
      onConfirm: () async {
        // Call API to suspend user
        final response = await ApiService.updateUserStatus(userId: user.id, status: 'suspended');
        
        if (response.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${user.name} has been suspended'),
              backgroundColor: Colors.orange,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to suspend: ${response.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }
  
  void _showDeleteUserConfirmation(User user) {
    context.showConfirmationModal(
      title: 'Delete User',
      message: 'Are you sure you want to delete ${user.name}? This action cannot be undone.',
      confirmText: 'DELETE',
      cancelText: 'CANCEL',
      onConfirm: () async {
        // Call API to delete user
        final response = await ApiService.deleteUser(user.id);
        
        if (response.success) {
          setState(() {
            _allUsers.remove(user);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${user.name} has been deleted'),
              backgroundColor: Colors.red,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete: ${response.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      isDestructive: true,
    );
  }
  
  void _showMessageModal(User user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AdminMessageModal(user: user),
    );
  }
  
  void _showLogoutConfirmation() {
    context.showConfirmationModal(
      title: 'Logout',
      message: 'Are you sure you want to logout?',
      confirmText: 'LOGOUT',
      cancelText: 'CANCEL',
      onConfirm: () async {
        // Call logout API
        await ApiService.logout();
        
        // Clear local session
        ApiService.clearSession();
        
        // Navigate to login
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
      },
    );
  }
}