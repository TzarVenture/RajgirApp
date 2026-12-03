import 'package:flutter/material.dart';
import '../auth/login_screen.dart';

/// Staff accounts (ORGANIZER / SUPER_ADMIN) sign in through the unified
/// auth endpoint (POST /auth/login) and are routed to [AdminDashboardScreen].
class AdminLoginScreen extends StatelessWidget {
  const AdminLoginScreen({super.key});

  @override
  Widget build(BuildContext context) => const LoginScreen();
}
