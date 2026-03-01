import 'package:flutter/material.dart';
import 'models.dart';
import 'data.dart';
import 'api_service.dart';
import 'client_dashboard.dart';
import 'fundi_dashboard.dart';
import 'admin_dashboard.dart';
import 'payment_page.dart';

/// Test wrapper pages for dashboard testing purposes.
/// These pages use the logged-in user from ApiService when available,
/// otherwise fall back to mock data for testing.

class TestClientDashboard extends StatelessWidget {
  const TestClientDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    // Use the current logged-in user if available and is a client
    final currentUser = ApiService.currentUser;
    if (currentUser != null && currentUser is Client) {
      return ClientDashboard(client: currentUser);
    }
    // Fall back to mock data for testing
    final client = MockData.clients.first;
    return ClientDashboard(client: client);
  }
}

class TestFundiDashboard extends StatelessWidget {
  const TestFundiDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    // Use the current logged-in user if available and is a fundi
    final currentUser = ApiService.currentUser;
    if (currentUser != null && currentUser is Fundi) {
      return FundiDashboard(fundi: currentUser);
    }
    // Fall back to mock data for testing
    final fundi = MockData.fundis.first;
    return FundiDashboard(fundi: fundi);
  }
}

class TestAdminDashboard extends StatelessWidget {
  const TestAdminDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    // Use the current logged-in user if available and is an admin
    final currentUser = ApiService.currentUser;
    if (currentUser != null && currentUser.role == UserRole.admin) {
      // Create Admin from User
      final admin = Admin(
        id: currentUser.id,
        name: currentUser.name,
        email: currentUser.email,
        phone: currentUser.phone,
        profileImage: currentUser.profileImage,
        location: currentUser.location,
        joinedAt: currentUser.joinedAt,
        isVerified: currentUser.isVerified,
        department: 'Operations',
        permissions: ['all'],
      );
      return AdminDashboard(admin: admin);
    }
    // Fall back to mock admin for testing
    final admin = Admin(
      id: 'admin_1',
      name: 'Test Admin',
      email: 'admin@fundi.com',
      phone: '+254700000000',
      isVerified: true,
      joinedAt: DateTime(2023, 1, 1),
      department: 'Operations',
      permissions: ['all'],
    );
    return AdminDashboard(admin: admin);
  }
}

class TestPaymentPage extends StatelessWidget {
  const TestPaymentPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Use mock data for testing the payment page
    final job = MockData.jobs.first;
    final fundi = MockData.fundis.first;
    final client = MockData.clients.first;
    return PaymentPage(job: job, fundi: fundi, client: client);
  }
}
