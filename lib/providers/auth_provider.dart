import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

enum AuthStatus {
  unknown,
  unauthenticated,
  needsProfile,
  authenticated,
}

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final User? firebaseUser;
  final bool isLoading;
  final String? error;

  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.firebaseUser,
    this.isLoading = false,
    this.error,
  });

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    User? firebaseUser,
    bool? isLoading,
    String? error,
    bool clearError = false,
    bool keepFirebaseUser = true,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      firebaseUser: keepFirebaseUser
          ? (firebaseUser ?? this.firebaseUser)
          : null,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : error ?? this.error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _authService;
  StreamSubscription? _userDocSub;

  AuthNotifier(this._authService) : super(const AuthState()) {
    _init();
  }

  void _init() {
    _authService.authStateChanges.listen((firebaseUser) async {
      await _userDocSub?.cancel();
      _userDocSub = null;

      if (firebaseUser == null) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }

      // ── Force refresh token so Firestore auth is ready ──────────────
      try {
        await firebaseUser.getIdToken(true);
      } catch (_) {}

      // ── Small delay to ensure token propagates to Firestore ──────────
      await Future.delayed(const Duration(milliseconds: 500));

      try {
        final exists =
            await _authService.userProfileExists(firebaseUser.uid);
        if (exists) {
          _userDocSub = _authService
              .userDocStream(firebaseUser.uid)
              .listen((user) {
            if (user != null) {
              state = AuthState(
                status: AuthStatus.authenticated,
                user: user,
              );
            }
          }, onError: (_) {});
        } else {
          state = AuthState(
            status: AuthStatus.needsProfile,
            firebaseUser: firebaseUser,
          );
        }
      } catch (e) {
        // If Firestore still fails, go to needsProfile
        state = AuthState(
          status: AuthStatus.needsProfile,
          firebaseUser: firebaseUser,
        );
      }
    });
  }

  // ─── Force refresh user ────────────────────────────────────────────────────
  Future<void> refreshUser() async {
    final fbUser = _authService.currentFirebaseUser;
    if (fbUser == null) return;
    try {
      await fbUser.getIdToken(true);
      final user = await _authService.fetchUser(fbUser.uid);
      state = AuthState(status: AuthStatus.authenticated, user: user);
    } catch (_) {}
  }

  // ─── Google Sign-In ───────────────────────────────────────────────────────
  Future<void> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _authService.signInWithGoogle();
      if (user == null) {
        state = state.copyWith(
            isLoading: false, status: AuthStatus.unauthenticated);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e.toString()),
        status: AuthStatus.unauthenticated,
      );
    }
  }

  // ─── Complete profile ─────────────────────────────────────────────────────
  Future<bool> completeProfile({
    required UserRole role,
    required String college,
    String? department,
    String? graduationYear,
    String? currentCompany,
    String? currentPosition,
  }) async {
    final fbUser = state.firebaseUser;
    if (fbUser == null) {
      state = state.copyWith(
          error: 'Session expired. Please sign in again.');
      return false;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      // Force token refresh before writing to Firestore
      await fbUser.getIdToken(true);
      await Future.delayed(const Duration(milliseconds: 300));

      final user = await _authService.createUserProfile(
        firebaseUser: fbUser,
        role: role,
        college: college,
        department: department,
        graduationYear: graduationYear,
        currentCompany: currentCompany,
        currentPosition: currentPosition,
      );
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return true;
    } catch (e) {
      state = AuthState(
        status: AuthStatus.needsProfile,
        firebaseUser: fbUser,
        isLoading: false,
        error: _friendlyError(e.toString()),
      );
      return false;
    }
  }

  // ─── Sign out ─────────────────────────────────────────────────────────────
  Future<void> signOut() async {
    await _userDocSub?.cancel();
    _userDocSub = null;
    await _authService.signOut();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void clearError() => state = state.copyWith(clearError: true);

  @override
  void dispose() {
    _userDocSub?.cancel();
    super.dispose();
  }

  String _friendlyError(String raw) {
    final e = raw.toLowerCase();
    if (e.contains('permission-denied') ||
        e.contains('permission_denied')) {
      return 'Permission denied. Please sign out and sign back in.';
    }
    if (e.contains('unavailable')) {
      return 'Service temporarily unavailable. Please try again.';
    }
    if (e.contains('network') || e.contains('timeout')) {
      return 'Network error. Please check your internet.';
    }
    if (e.contains('cancelled') || e.contains('canceled')) {
      return 'Sign-in was cancelled.';
    }
    return 'Error: $raw';
  }
}

// ─── Providers ────────────────────────────────────────────────────────────────
final authProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authServiceProvider));
});

final currentUserProvider = Provider<UserModel?>((ref) {
  return ref.watch(authProvider).user;
});

final isAuthLoadingProvider = Provider<bool>((ref) {
  return ref.watch(authProvider).isLoading;
});