
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Register a new user
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final response = await _supabase.auth.signUp(
      email: email,
      password: password,
      data: {
        'full_name': fullName,
      },
    );

    return response;
  }

  // Login an existing user
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final response = await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );

    return response;
  }

  // Logout the current user
  Future<void> logout() async {
    await _supabase.auth.signOut();
  }

  // Get the currently logged-in user
  User? get currentUser {
    return _supabase.auth.currentUser;
  }

  // Check if a user is logged in
  bool get isLoggedIn {
    return currentUser != null;
  }
}
