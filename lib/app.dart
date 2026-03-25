import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';
import 'landing_page.dart';
import 'home_page.dart';
import 'fundis_page.dart';
import 'jobs_page.dart';
import 'test_dashboards.dart';
import 'admin_dashboard.dart';
import 'fundi_dashboard.dart';
import 'client_dashboard.dart';
import 'models.dart';
import 'api_service.dart';
import 'location_service.dart';

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  bool _isInitialized = false;
  bool _isFirstVisit = false;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Initialize session from SharedPreferences
    await ApiService.initSession();
    
    // Verify session with server if user exists (but don't logout if expired - keep local session)
    if (ApiService.isLoggedIn) {
      await ApiService.checkSession();
      // Start location tracking for already logged in users
      LocationService.startLocationTracking();
    }
    
    // Check if first visit
    final prefs = await SharedPreferences.getInstance();
    final hasVisited = prefs.getBool('has_visited') ?? false;
    if (!hasVisited) {
      await prefs.setBool('has_visited', true);
    }
    
    if (mounted) {
      setState(() {
        _isInitialized = true;
        _isFirstVisit = !hasVisited;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fundi Marketplace',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _isInitialized
          ? (_isFirstVisit ? const LandingPage() : const HomePage())
          : const Scaffold(
              body: Center(
                child: CircularProgressIndicator(
                  color: Color(0xFFB87333),
                ),
              ),
            ),
      routes: {
        '/home': (context) => const HomePage(),
        '/fundis': (context) => const FundisPage(),
        '/jobs': (context) => const JobsPage(),
        '/client_dashboard': (context) {
          final user = ModalRoute.of(context)?.settings.arguments as User?;
          if (user == null) return const ClientDashboard();
          return ClientDashboard(client: Client(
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
          ));
        },
        '/fundi_dashboard': (context) {
          final user = ModalRoute.of(context)?.settings.arguments as User?;
          if (user == null) return const FundiDashboard();
          return FundiDashboard(fundi: Fundi(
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
            skills: const [],
            hourlyRate: 0,
          ));
        },
        '/admin_dashboard': (context) {
          final user = ModalRoute.of(context)?.settings.arguments as User?;
          return AdminDashboard(admin: user);
        },
        '/payment_page': (context) => const TestPaymentPage(),
      },
    );
  }
}