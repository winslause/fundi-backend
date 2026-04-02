import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cached_network_image/cached_network_image.dart';
import 'models.dart';
import 'data.dart';
import 'auth.dart';
import 'api_service.dart';
import 'components.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ScrollController _scrollController = ScrollController();
  bool _isMobileMenuOpen = false;
  
  // Featured fundi slideshow
  int _currentFundiIndex = 0;
  late List<Fundi> _featuredFundis;
  bool _isMobile = true; // Default to true, will be updated on first build
  Timer? _slideshowTimer;
  bool _slideshowStarted = false;
  
  // API Data
  List<Category> _categories = [];
  List<Job> _jobs = [];
  bool _isLoadingData = true;
  String? _dataError;
  
  @override
  void initState() {
    super.initState();
    _featuredFundis = MockData.getFeaturedFundis();
    _loadHomepageData();
  }
  
  Future<void> _loadHomepageData() async {
    setState(() {
      _isLoadingData = true;
      _dataError = null;
    });
    
    try {
      final response = await ApiService.getHomepageData();
      
      if (response.success && response.data != null) {
        setState(() {
          // Parse categories from API
          final categoriesData = response.data['categories'] as List<dynamic>? ?? [];
          _categories = categoriesData.map((c) => Category(
            id: c['id']?.toString() ?? '',
            name: c['name'] ?? '',
            icon: c['icon'] ?? '🔧',
            color: _parseColor(c['color']),
          )).toList();
          
          // Parse featured fundis from API
          final fundisData = response.data['featured_fundis'] as List<dynamic>? ?? [];
          _featuredFundis = fundisData.map((f) => _parseFundi(f)).toList();
          
          // Parse jobs from API
          final jobsData = response.data['featured_jobs'] as List<dynamic>? ?? [];
          _jobs = jobsData.map((j) => _parseJob(j)).toList();
          
          _isLoadingData = false;
        });
      } else {
        // Use fallback data if API fails
        setState(() {
          _categories = MockData.categories;
          _featuredFundis = MockData.getFeaturedFundis();
          _jobs = MockData.getLatestJobs();
          _dataError = response.message;
          _isLoadingData = false;
        });
      }
    } catch (e) {
      // Use fallback data on error
      setState(() {
        _categories = MockData.categories;
        _featuredFundis = MockData.getFeaturedFundis();
        _jobs = MockData.getLatestJobs();
        _dataError = e.toString();
        _isLoadingData = false;
      });
    }
  }
  
  Color _parseColor(String? colorHex) {
    if (colorHex == null || colorHex.isEmpty) return Colors.blue;
    try {
      return Color(int.parse(colorHex.replaceFirst('#', '0xFF')));
    } catch (_) {
      return Colors.blue;
    }
  }
  
  bool _parseBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is int) return value == 1;
    if (value is String) return value == '1' || value.toLowerCase() == 'true';
    return false;
  }
  
  Fundi _parseFundi(Map<String, dynamic> f) {
    return Fundi(
      id: f['id']?.toString() ?? '',
      name: f['name'] ?? '',
      email: f['email'] ?? '',
      phone: f['phone'] ?? '',
      profileImage: ApiService.getFullImageUrl(f['profile_image']),
      location: f['location'],
      joinedAt: f['created_at'] != null ? DateTime.tryParse(f['created_at']) ?? DateTime.now() : DateTime.now(),
      // Handle is_verified and is_featured which might be int or bool
      isVerified: _parseBool(f['is_verified']),
      isFeatured: _parseBool(f['is_featured']),
      rating: (f['rating'] ?? 0).toDouble(),
      reviewCount: f['review_count'] ?? 0,
      title: f['title'] ?? '',
      bio: f['bio'] ?? '',
      skills: (f['skills'] is String) 
          ? (f['skills'] as String).split(', ')
          : List<String>.from(f['skills'] ?? []),
      certifications: List<String>.from(f['certifications'] ?? []),
      hourlyRate: (f['hourly_rate'] ?? 0).toDouble(),
      jobsCompleted: f['jobs_completed'] ?? 0,
      earnings: (f['earnings'] ?? 0).toDouble(),
      isAvailable: _parseBool(f['is_available']),
      languages: List<String>.from(f['languages'] ?? ['English']),
    );
  }
  
  Job _parseJob(Map<String, dynamic> j) {
    return Job(
      id: j['unique_id'] ?? j['id']?.toString() ?? '',
      title: j['title'] ?? '',
      description: j['description'] ?? '',
      categoryId: j['category_id']?.toString() ?? '',
      clientId: j['client_id']?.toString() ?? '',
      budget: (j['budget'] ?? 0).toDouble(),
      location: j['location'] ?? '',
      postedAt: j['posted_at'] != null ? DateTime.tryParse(j['posted_at']) ?? DateTime.now() : DateTime.now(),
      deadline: j['deadline'] != null ? DateTime.tryParse(j['deadline']) : null,
      status: _parseJobStatus(j['status']),
      requiredSkills: List<String>.from(j['required_skills'] ?? []),
      attachments: List<String>.from(j['attachments'] ?? []),
      isFeatured: _parseBool(j['is_featured']),
      applicationsCount: j['applications_count'] ?? 0,
      // Client info from database
      clientName: j['client_name'],
      clientImage: ApiService.getFullImageUrl(j['client_image']),
      clientRating: j['client_rating'] != null ? (j['client_rating'] is double ? j['client_rating'] : (j['client_rating'] is int ? (j['client_rating'] as int).toDouble() : double.tryParse(j['client_rating']?.toString() ?? '0') ?? 0.0)) : null,
      clientReviewCount: j['client_review_count'],
    );
  }
  
  JobStatus _parseJobStatus(String? status) {
    switch (status) {
      case 'open': return JobStatus.open;
      case 'in_progress': return JobStatus.inProgress;
      case 'completed': return JobStatus.completed;
      case 'cancelled': return JobStatus.cancelled;
      default: return JobStatus.open;
    }
  }
  
  void _startFundiSlideshow() {
    if (_slideshowStarted) return;
    _slideshowStarted = true;
    
    _slideshowTimer?.cancel();
    _slideshowTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) {
        setState(() {
          if (_isMobile) {
            // Mobile: show 1 fundi at a time
            _currentFundiIndex = (_currentFundiIndex + 1) % _featuredFundis.length;
          } else {
            // Desktop: show 2 fundis at a time (advance by pairs)
            int totalPairs = (_featuredFundis.length / 2).ceil();
            int currentPair = _currentFundiIndex ~/ 2;
            int nextPair = (currentPair + 1) % totalPairs;
            _currentFundiIndex = nextPair * 2;
          }
        });
      }
    });
  }
  
  @override
  void dispose() {
    _scrollController.dispose();
    _slideshowTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Determine if we're on mobile
          bool isMobile = constraints.maxWidth < 800;
          bool isTablet = constraints.maxWidth >= 800 && constraints.maxWidth < 1200;
          
          // Check if running on mobile APK (not web and is mobile screen)
          bool isMobileApk = !kIsWeb && isMobile;
          
          // Update _isMobile and handle slideshow
          if (_isMobile != isMobile) {
            _isMobile = isMobile;
            // Reset index when switching between mobile and desktop
            _currentFundiIndex = 0;
          }
          
          // Start slideshow on first build
          if (!_slideshowStarted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _startFundiSlideshow();
            });
          }
          
          return Stack(
            children: [
              // Background with metallic gradient
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFFE8E8E8), // Light silver
                      const Color(0xFFD0D0D0), // Medium silver
                      const Color(0xFFB8B8B8), // Dark silver
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
              
              // Main content (rendered first, so behind the menu)
              CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // Responsive Navigation Bar
                  SliverAppBar(
                    expandedHeight: isMobileApk ? 120 : (isMobile ? 80 : 100),
                    floating: true,
                    pinned: true,
                    snap: true,
                    toolbarHeight: isMobileApk ? 120 : (isMobile ? 80 : 100),
                    backgroundColor: const Color(0xFFC0C0C0),
                    elevation: 0,
                    primary: false, // AppHeader handles status bar padding
                    flexibleSpace: AppHeader(
                      isMobile: isMobile,
                      isTablet: isTablet,
                      currentPage: 'home',
                      scrollController: _scrollController,
                      isMobileMenuOpen: _isMobileMenuOpen,
                      onMenuToggle: () {
                        setState(() {
                          _isMobileMenuOpen = !_isMobileMenuOpen;
                        });
                      },
                    ),
),

                  // Hero Section
                  SliverToBoxAdapter(
                    child: Container(
                      constraints: BoxConstraints(
                        minHeight: isMobile ? 400 : 500,
                      ),
                      decoration: BoxDecoration(
                        image: const DecorationImage(
                          image: NetworkImage(
                            'https://images.unsplash.com/photo-1504307651254-35680f356dfd?ixlib=rb-4.0.3&auto=format&fit=crop&w=2070&q=80',
                          ),
                          fit: BoxFit.cover,
                        ),
                      ),
                      child: Container(
                        constraints: BoxConstraints(
                          minHeight: isMobile ? 400 : 500,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.black.withOpacity(0.6),
                              Colors.transparent,
                              const Color(0xFFB87333).withOpacity(0.3),
                            ],
                          ),
                        ),
                        child: SafeArea(
                          child: Padding(
                            padding: EdgeInsets.all(isMobile ? 24 : 40),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SKILLED ARTISANS',
                                    style: TextStyle(
                                      fontSize: isMobile ? 16 : 20,
                                      fontWeight: FontWeight.w300,
                                      color: Colors.white,
                                      letterSpacing: 4,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    isMobile
                                        ? 'Hire Trusted\nFundis'
                                        : 'Hire Trusted Fundis',
                                    style: TextStyle(
                                      fontSize: isMobile ? 40 : 64,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      height: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Container(
                                    width: isMobile ? 300 : 500,
                                    child: Text(
                                      'Connect with verified professionals for all your home improvement and repair needs.',
                                      style: TextStyle(
                                        fontSize: isMobile ? 14 : 16,
                                        color: Colors.white.withOpacity(0.9),
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 32),
                                  if (!isMobile)
                                    Row(
                                      children: [
                                        _buildHeroButton(
                                          text: 'POST A JOB',
                                          onTap: () => AuthModals.showRegisterModal(context),
                                          isPrimary: true,
                                        ),
                                        const SizedBox(width: 16),
                                        _buildHeroButton(
                                          text: 'FIND WORK',
                                          onTap: () => AuthModals.showRegisterModal(context),
                                          isPrimary: false,
                                        ),
                                      ],
                                    ),
                                  if (isMobile)
                                    Column(
                                      children: [
                                        _buildHeroButton(
                                          text: 'POST A JOB',
                                          onTap: () => AuthModals.showRegisterModal(context),
                                          isPrimary: true,
                                        ),
                                        const SizedBox(height: 12),
                                        _buildHeroButton(
                                          text: 'FIND WORK',
                                          onTap: () => AuthModals.showRegisterModal(context),
                                          isPrimary: false,
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  
                  // How It Works Section
                  SliverToBoxAdapter(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        vertical: isMobile ? 40 : 60,
                        horizontal: isMobile ? 20 : 40,
                      ),
                      child: Column(
                        children: [
                          _buildSectionTitle(
                            'HOW IT WORKS',
                            'Simple steps to get started',
                            isMobile,
                          ),
                          const SizedBox(height: 40),
                          
                          // Steps Grid
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: isMobile ? 1 : (isTablet ? 2 : 3),
                            childAspectRatio: isMobile ? 1.5 : 1.2,
                            mainAxisSpacing: 20,
                            crossAxisSpacing: 20,
                            children: [
                              _buildStepCard(
                                number: '01',
                                title: 'Post a Job',
                                description: 'Describe your project and set your budget',
                                icon: Icons.post_add,
                                color: const Color(0xFFB87333),
                              ),
                              _buildStepCard(
                                number: '02',
                                title: 'Get Bids',
                                description: 'Receive proposals from skilled fundis',
                                icon: Icons.assignment_turned_in,
                                color: const Color(0xFFCD7F32),
                              ),
                              _buildStepCard(
                                number: '03',
                                title: 'Hire & Relax',
                                description: 'Choose the best fundi and get the job done',
                                icon: Icons.thumb_up,
                                color: const Color(0xFF8C7853),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Featured Jobs Section
                  SliverToBoxAdapter(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        vertical: isMobile ? 40 : 60,
                        horizontal: isMobile ? 20 : 40,
                      ),
                      color: const Color(0xFFF5F5F5),
                      child: Column(
                        children: [
                          _buildSectionTitle(
                            'FEATURED JOBS',
                            'Latest opportunities',
                            isMobile,
                          ),
                          const SizedBox(height: 40),
                          
                          // Jobs Grid - 2 columns on mobile, 4 columns on desktop
                          _isLoadingData
                              ? _buildLoadingIndicator()
                              : _jobs.isEmpty
                                  ? _buildEmptyJobs()
                                  : GridView.builder(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: isMobile ? 2 : 4,
                                        crossAxisSpacing: isMobile ? 12 : 20,
                                        mainAxisSpacing: isMobile ? 12 : 20,
                                        childAspectRatio: isMobile ? 0.85 : 1.3,
                                      ),
                                      itemCount: _jobs.length,
                                      itemBuilder: (context, index) {
                                        return _buildJobCard(_jobs[index], isMobile);
                                      },
                                    ),
                          
                          const SizedBox(height: 30),
                          
                          // View All Jobs Button
                          Center(
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFB87333), Color(0xFFCD7F32)],
                                ),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    Navigator.pushNamed(context, '/jobs');
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'VIEW ALL JOBS',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            fontSize: isMobile ? 13 : 14,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          Icons.arrow_forward,
                                          color: Colors.white,
                                          size: isMobile ? 18 : 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Categories Section
                  SliverToBoxAdapter(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        vertical: isMobile ? 40 : 60,
                        horizontal: isMobile ? 20 : 40,
                      ),
                      child: Column(
                        children: [
                          _buildSectionTitle(
                            'CATEGORIES',
                            'Browse by service type',
                            isMobile,
                          ),
                          const SizedBox(height: 40),
                          
                          // Categories Grid
                          _isLoadingData
                              ? _buildLoadingIndicator()
                              : _categories.isEmpty
                                  ? Center(child: Text('No categories available'))
                                  : GridView.builder(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: isMobile ? 2 : (isTablet ? 3 : 4),
                                        crossAxisSpacing: 16,
                                        mainAxisSpacing: 16,
                                        childAspectRatio: isMobile ? 1.2 : 1.1,
                                      ),
                                      itemCount: _categories.length,
                                      itemBuilder: (context, index) {
                                        return _buildCategoryCard(_categories[index]);
                                      },
                                    ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Featured Fundis Section
                  SliverToBoxAdapter(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        vertical: isMobile ? 40 : 60,
                        horizontal: isMobile ? 20 : 40,
                      ),
                      color: const Color(0xFFF5F5F5),
                      child: Column(
                        children: [
                          _buildSectionTitle(
                            'FEATURED FUNDIS',
                            'Top-rated professionals',
                            isMobile,
                          ),
                          const SizedBox(height: 40),
                          
                          // Fundi Slideshow
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 500),
                            transitionBuilder: (Widget child, Animation<double> animation) {
                              return FadeTransition(
                                opacity: animation,
                                child: child,
                              );
                            },
                            child: Container(
                              key: ValueKey<int>(_currentFundiIndex),
                              height: isMobile ? 180 : 220,
                              child: isMobile
                                  ? _buildFeaturedFundiCard(
                                      _featuredFundis[_currentFundiIndex], 
                                      isMobile
                                    )
                                  : Row(
                                      children: [
                                        Expanded(
                                          child: _buildFeaturedFundiCard(
                                            _featuredFundis[_currentFundiIndex % _featuredFundis.length],
                                            isMobile,
                                          ),
                                        ),
                                        const SizedBox(width: 20),
                                        Expanded(
                                          child: _buildFeaturedFundiCard(
                                            _featuredFundis[(_currentFundiIndex + 1) % _featuredFundis.length],
                                            isMobile,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                          
                          const SizedBox(height: 20),
                          
                          // Slideshow Indicators
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              isMobile ? _featuredFundis.length : (_featuredFundis.length / 2).ceil(),
                              (index) {
                                bool isActive;
                                if (isMobile) {
                                  isActive = index == _currentFundiIndex;
                                } else {
                                  isActive = index == (_currentFundiIndex ~/ 2);
                                }
                                return _buildSlideIndicator(isActive, isMobile);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Contact Us Section
                  SliverToBoxAdapter(
                    child: ContactUsSection(isMobile: isMobile, isTablet: isTablet),
                  ),
                  
                  // Footer
                  SliverToBoxAdapter(
                    child: AppFooter(isMobile: isMobile, isTablet: isTablet),
                  ),
                ],
              ),
              
              // Mobile Menu Overlay (rendered last, so on top)
              if (isMobile && _isMobileMenuOpen)
                Positioned(
                  top: isMobileApk ? 120 : 80,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Material(
                    elevation: 100,
                    shadowColor: Colors.black54,
                    child: Container(
                      color: const Color(0xFFC0C0C0).withOpacity(0.98),
                      child: SingleChildScrollView(
                        child: MobileMenu(
                          currentPage: 'home',
                          scrollController: _scrollController,
                          onClose: () {
                            setState(() {
                              _isMobileMenuOpen = false;
                            });
                          },
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
  
  // Helper Methods
  
  Widget _buildHeroButton({
    required String text,
    required VoidCallback onTap,
    required bool isPrimary,
  }) {
    return Container(
      width: 200,
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: isPrimary
            ? const LinearGradient(
                colors: [Color(0xFFB87333), Color(0xFFCD7F32)],
              )
            : null,
        color: isPrimary ? null : Colors.white.withOpacity(0.2),
        border: isPrimary ? null : Border.all(color: Colors.white),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                color: isPrimary ? Colors.white : Colors.white,
                fontWeight: FontWeight.w500,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, String subtitle, bool isMobile) {
    return Column(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: isMobile ? 12 : 14,
            fontWeight: FontWeight.w300,
            color: const Color(0xFFB87333),
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: isMobile ? 24 : 32,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF2C2C2C),
          ),
        ),
      ],
    );
  }
  
  Widget _buildStepCard({
    required String number,
    required String title,
    required String description,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 16),
          Text(
            number,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: color.withOpacity(0.2),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildFeaturedFundiCard(Fundi fundi, bool isMobile) {
    return Container(
      height: isMobile ? 180 : 200,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: isMobile
          ? Row(
              children: [
                // Image for mobile (side layout to reduce height)
                Container(
                  width: 100,
                  height: 180,
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(12),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CachedNetworkImage(
                    imageUrl: fundi.profileImage ?? 'https://images.unsplash.com/photo-1560250097-0b93528c311a?w=150',
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.grey.shade200,
                      child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.person, size: 40, color: Colors.grey),
                    ),
                  ),
                ),
                // Details for mobile
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: _buildFundiDetails(fundi, isMobile),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                // Image for desktop
                Container(
                  width: 80,
                  height: 200,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(12),
                    ),
                    image: DecorationImage(
                      image: NetworkImage(
                        fundi.profileImage ?? 'https://images.unsplash.com/photo-1560250097-0b93528c311a?w=150',
                      ),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                // Details for desktop
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: _buildFundiDetails(fundi, isMobile),
                  ),
                ),
              ],
            ),
    );
  }
  
  Widget _buildFundiDetails(Fundi fundi, bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                fundi.name,
                style: TextStyle(
                  fontSize: isMobile ? 14 : 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2C2C2C),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (fundi.isVerified)
              Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.green,
                ),
                child: Icon(Icons.check, size: isMobile ? 8 : 7, color: Colors.white),
              ),
          ],
        ),
        const SizedBox(height: 1),
        Text(
          fundi.title,
          style: TextStyle(
            fontSize: isMobile ? 10 : 9,
            color: Colors.grey.shade600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            ...List.generate(5, (index) {
              return Icon(
                index < fundi.rating.floor()
                    ? Icons.star
                    : Icons.star_border,
                color: const Color(0xFFB87333),
                size: isMobile ? 12 : 10,
              );
            }),
            const SizedBox(width: 2),
            Text(
              '(${fundi.reviewCount})',
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: isMobile ? 8 : 7,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Wrap(
          spacing: 2,
          runSpacing: 2,
          children: fundi.skills.take(isMobile ? 2 : 2).map((skill) {
            return Container(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 4 : 3, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                skill,
                style: TextStyle(
                  fontSize: isMobile ? 8 : 7,
                  color: Colors.grey.shade700,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rate', style: TextStyle(fontSize: isMobile ? 8 : 7, color: Colors.grey)),
                Text(
                  MockData.formatCurrency(fundi.hourlyRate),
                  style: TextStyle(
                    fontSize: isMobile ? 12 : 11,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFB87333),
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('Jobs', style: TextStyle(fontSize: isMobile ? 8 : 7, color: Colors.grey)),
                Text(
                  '${fundi.jobsCompleted}',
                  style: TextStyle(
                    fontSize: isMobile ? 12 : 11,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF2C2C2C),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
  
  Widget _buildSlideIndicator(bool isActive, bool isMobile) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      width: isActive ? (isMobile ? 20 : 24) : (isMobile ? 6 : 8),
      height: isMobile ? 5 : 6,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        color: isActive ? const Color(0xFFB87333) : Colors.grey.shade300,
      ),
    );
  }
  
  Widget _buildLoadingIndicator() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(40),
        child: CircularProgressIndicator(
          color: Color(0xFFB87333),
        ),
      ),
    );
  }
  
  Widget _buildEmptyJobs() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          children: [
            Icon(Icons.work_off, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No jobs available',
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildCategoryCard(Category category) {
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  category.icon,
                  style: const TextStyle(fontSize: 32),
                ),
                const SizedBox(height: 8),
                Text(
                  category.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildJobCard(Job job, bool isMobile) {
    // Use client info from job if available (from API), otherwise fallback to MockData
    final clientName = job.clientName ?? MockData.getClientById(job.clientId)?.name ?? 'Unknown';
    final category = _categories.isNotEmpty 
        ? _categories.firstWhere(
            (c) => c.id == job.categoryId, 
            orElse: () => Category(id: 'unknown', name: 'Unknown', icon: '🔧', color: Colors.grey)
          )
        : MockData.categories.firstWhere(
            (c) => c.id == job.categoryId,
            orElse: () => MockData.categories.first
          );
    
    // Responsive sizing for compact mobile cards
    final padding = isMobile ? 10.0 : 16.0;
    final iconSize = isMobile ? 12.0 : 16.0;
    final titleSize = isMobile ? 11.0 : 14.0;
    final clientSize = isMobile ? 9.0 : 11.0;
    final descSize = isMobile ? 9.0 : 12.0;
    final budgetSize = isMobile ? 11.0 : 14.0;
    final labelSize = isMobile ? 8.0 : 10.0;
    
    return Container(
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
          onTap: () => _showJobDetailsModal(job, isMobile),
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(isMobile ? 6 : 8),
                      decoration: BoxDecoration(
                        color: category.color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(category.icon, style: TextStyle(fontSize: iconSize)),
                    ),
                    SizedBox(width: isMobile ? 6 : 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.title,
                            style: TextStyle(
                              fontSize: titleSize,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF2C2C2C),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            clientName,
                            style: TextStyle(
                              fontSize: clientSize,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (job.isFeatured)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 4 : 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFB87333),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'FEATURED',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isMobile ? 6 : 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: isMobile ? 6 : 12),
                // Job Images
                if (job.attachments.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(bottom: isMobile ? 4 : 8),
                    child: SizedBox(
                      height: isMobile ? 40 : 60,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: job.attachments.length,
                        itemBuilder: (context, index) {
                          return Container(
                            width: isMobile ? 50 : 70,
                            margin: EdgeInsets.only(right: isMobile ? 4 : 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: Colors.grey.shade200,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: CachedNetworkImage(
                                imageUrl: job.attachments[index],
                                fit: BoxFit.cover,
                                placeholder: (context, url) => Container(
                                  color: Colors.grey.shade200,
                                  child: Center(
                                    child: SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                  ),
                                ),
                                errorWidget: (context, url, error) => Icon(
                                  Icons.image_not_supported,
                                  size: isMobile ? 16 : 24,
                                  color: Colors.grey.shade400,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                // Description
                Flexible(
                  child: Text(
                    job.description,
                    maxLines: isMobile ? 2 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: descSize,
                      color: Colors.grey.shade700,
                      height: 1.3,
                    ),
                  ),
                ),
                SizedBox(height: isMobile ? 4 : 8),
                // Footer
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Budget', style: TextStyle(fontSize: labelSize, color: Colors.grey.shade500)),
                          Text(
                            MockData.formatCurrency(job.budget),
                            style: TextStyle(
                              fontSize: budgetSize,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFB87333),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  void _showJobDetailsModal(Job job, bool isMobile) {
    // Use client info from job if available (from API), otherwise fallback to MockData
    final clientName = job.clientName ?? MockData.getClientById(job.clientId)?.name ?? 'Unknown';
    final clientRating = job.clientRating ?? MockData.getClientById(job.clientId)?.rating ?? 0;
    final clientReviewCount = job.clientReviewCount ?? MockData.getClientById(job.clientId)?.reviewCount ?? 0;
    final client = MockData.getClientById(job.clientId);
    final category = MockData.categories.firstWhere((c) => c.id == job.categoryId);
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: category.color.withOpacity(0.1),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(category.icon, style: const TextStyle(fontSize: 24)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2C2C2C),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: category.color.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                category.name,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: category.color,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (job.isFeatured) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFB87333),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'FEATURED',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                    color: Colors.grey.shade600,
                  ),
                ],
              ),
            ),
            
            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Client Info
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: const Color(0xFFB87333).withOpacity(0.1),
                            child: Text(
                              clientName.split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join(),
                              style: const TextStyle(
                                color: Color(0xFFB87333),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Posted by',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                                Text(
                                  clientName,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF2C2C2C),
                                  ),
                                ),
                                if (client?.isVerified ?? false)
                                  Row(
                                    children: [
                                      Icon(Icons.verified, size: 14, color: Colors.green.shade600),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Verified Client',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.green.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.star, size: 14, color: Colors.amber.shade600),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${clientRating.toStringAsFixed(1)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF2C2C2C),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '$clientReviewCount reviews',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Budget and Timeline
                    Row(
                      children: [
                        Expanded(
                          child: _buildDetailCard(
                            icon: Icons.payments_outlined,
                            label: 'Budget',
                            value: MockData.formatCurrency(job.budget),
                            color: const Color(0xFFB87333),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildDetailCard(
                            icon: Icons.schedule,
                            label: 'Deadline',
                            value: job.deadline != null 
                                ? '${job.deadline!.difference(DateTime.now()).inDays} days left'
                                : 'Flexible',
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 12),
                    
                    Row(
                      children: [
                        Expanded(
                          child: _buildDetailCard(
                            icon: Icons.location_on_outlined,
                            label: 'Location',
                            value: job.location,
                            color: Colors.green.shade700,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildDetailCard(
                            icon: Icons.people_outline,
                            label: 'Applications',
                            value: '${job.applicationsCount} fundis',
                            color: Colors.purple.shade700,
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Job Images
                    if (job.attachments.isNotEmpty) ...[
                      const Text(
                        'Job Images',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C2C2C),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 120,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: job.attachments.length,
                          itemBuilder: (context, index) {
                            return GestureDetector(
                              onTap: () => _showImagePreview(context, job.attachments[index], job.attachments),
                              child: Container(
                                width: 160,
                                margin: const EdgeInsets.only(right: 12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: Colors.grey.shade200,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: CachedNetworkImage(
                                    imageUrl: job.attachments[index],
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      color: Colors.grey.shade200,
                                      child: const Center(
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) => Container(
                                      color: Colors.grey.shade200,
                                      child: const Icon(Icons.image_not_supported, size: 40, color: Colors.grey),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    
                    // Description
                    const Text(
                      'Description',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2C2C2C),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      job.description,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                        height: 1.6,
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Required Skills
                    const Text(
                      'Required Skills',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2C2C2C),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: job.requiredSkills.map((skill) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: category.color.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: category.color.withOpacity(0.3)),
                          ),
                          child: Text(
                            skill,
                            style: TextStyle(
                              fontSize: 13,
                              color: category.color,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Posted date
                    Row(
                      children: [
                        Icon(Icons.access_time, size: 16, color: Colors.grey.shade500),
                        const SizedBox(width: 8),
                        Text(
                          'Posted ${MockData.formatDate(job.postedAt)}',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            
            // Apply Button
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.bookmark_border),
                        label: const Text('Save Job'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2C2C2C),
                          side: const BorderSide(color: Color(0xFF2C2C2C)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          gradient: const LinearGradient(
                            colors: [Color(0xFFB87333), Color(0xFFCD7F32)],
                          ),
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            // TODO: Navigate to apply page
                          },
                          icon: const Icon(Icons.send, color: Colors.white),
                          label: const Text('Apply Now'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildDetailCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade500,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showImagePreview(BuildContext context, String imageUrl, List<String> allImages) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Image
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 3.0,
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  placeholder: (context, url) => Container(
                    width: 300,
                    height: 300,
                    color: Colors.grey.shade200,
                    child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  errorWidget: (context, url, error) => Container(
                    width: 300,
                    height: 300,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.image_not_supported, size: 60, color: Colors.grey),
                  ),
                ),
              ),
            ),
            // Close button
            Positioned(
              top: 0,
              right: 0,
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 20),
                ),
              ),
            ),
            // Image thumbnails
            if (allImages.length > 1)
              Positioned(
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: allImages.asMap().entries.map((entry) {
                      final isSelected = entry.value == imageUrl;
                      return GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          _showImagePreview(context, entry.value, allImages);
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            border: isSelected
                                ? Border.all(color: const Color(0xFFB87333), width: 2)
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: CachedNetworkImage(
                              imageUrl: entry.value,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: Colors.grey.shade300,
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: Colors.grey.shade300,
                                child: const Icon(Icons.image, size: 20, color: Colors.grey),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}