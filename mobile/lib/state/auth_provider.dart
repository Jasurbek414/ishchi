import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/enums.dart';
import 'app_lock_provider.dart';
import 'app_settings_provider.dart';
import 'application_providers.dart';
import 'chat_provider.dart';
import 'contract_providers.dart';
import 'core_providers.dart';
import 'employer_providers.dart';
import 'in_app_notification_provider.dart';
import 'job_providers.dart';
import 'kyc_providers.dart';
import 'profile_provider.dart';
import 'promo_banner_providers.dart';
import 'saved_jobs_provider.dart';
import 'saved_search_providers.dart';
import 'wallet_provider.dart';
import 'worker_providers.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  const AuthState({required this.status, this.role, this.userId});

  final AuthStatus status;
  final UserRole? role;
  final int? userId;

  static const initial = AuthState(status: AuthStatus.unknown);

  AuthState copyWith({AuthStatus? status, UserRole? role, int? userId}) => AuthState(
        status: status ?? this.status,
        role: role ?? this.role,
        userId: userId ?? this.userId,
      );
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._ref) : super(AuthState.initial) {
    _ref.read(apiClientProvider).onSessionExpired = () {
      _forceLocalSignOut();
    };
    _restore();
  }

  final Ref _ref;

  Future<void> _restore() async {
    final storage = _ref.read(tokenStorageProvider);
    final results = await Future.wait([
      storage.accessToken,
      storage.role,
      storage.userId,
      Future.delayed(const Duration(milliseconds: 220)),
    ]);
    final token = results[0] as String?;
    final roleStr = results[1] as String?;
    final userId = results[2] as int?;

    if (token != null && roleStr != null && userId != null) {
      // Proactively refresh an expired access token while still on splash so the
      // home screen does not fire a burst of failing 401 calls.
      final valid = await _ref.read(apiClientProvider).ensureFreshSession();
      if (!valid) {
        await _forceLocalSignOut();
        return;
      }
      final updatedRole = (await storage.role) ?? roleStr;
      final updatedUserId = (await storage.userId) ?? userId;
      state = AuthState(
        status: AuthStatus.authenticated,
        role: UserRole.fromApi(updatedRole),
        userId: updatedUserId,
      );
    } else {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<void> _forceLocalSignOut() async {
    final prevUserId = state.userId;
    await _ref.read(tokenStorageProvider).clear();
    if (prevUserId != null) {
      try {
        await _ref.read(localCacheProvider).clearUser(prevUserId);
        await InAppNotificationNotifier.clearForUser(_ref.read(sharedPreferencesProvider), prevUserId);
      } catch (_) {}
    }
    _ref.read(appLockProvider.notifier).resetOnLogout();
    _invalidateUserScopedProviders();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> login({required String phone, required String password}) async {
    final result = await _ref.read(authRepositoryProvider).login(phone: phone, password: password);
    await _ref.read(tokenStorageProvider).saveSession(
          accessToken: result.accessToken,
          refreshToken: result.refreshToken,
          userId: result.userId,
          role: result.role.apiValue,
        );
    _invalidateUserScopedProviders();
    state = AuthState(status: AuthStatus.authenticated, role: result.role, userId: result.userId);
  }

  Future<void> switchRole({List<int>? professionIds}) async {
    final result = await _ref.read(authRepositoryProvider).switchRole(professionIds: professionIds);
    await _ref.read(tokenStorageProvider).saveSession(
          accessToken: result.accessToken,
          refreshToken: result.refreshToken,
          userId: result.userId,
          role: result.role.apiValue,
        );
    _invalidateUserScopedProviders();
    state = AuthState(status: AuthStatus.authenticated, role: result.role, userId: result.userId);
  }

  Future<void> logout() async {
    final storage = _ref.read(tokenStorageProvider);
    final refreshToken = await storage.refreshToken;
    if (refreshToken != null) {
      try {
        await _ref.read(authRepositoryProvider).logout(refreshToken);
      } catch (_) {}
    }
    await _forceLocalSignOut();
  }

  Future<void> deleteAccount() async {
    await _ref.read(authRepositoryProvider).deleteAccount();
    await _forceLocalSignOut();
  }

  void _invalidateUserScopedProviders() {
    _ref.invalidate(profileProvider);
    _ref.invalidate(walletProvider);
    _ref.invalidate(walletTransactionsProvider);
    _ref.invalidate(starTransactionsProvider);
    _ref.invalidate(chatThreadsProvider);
    _ref.invalidate(savedJobsProvider);
    _ref.invalidate(savedSearchesProvider);
    _ref.invalidate(myApplicationsProvider);
    _ref.invalidate(contractStatusProvider);
    _ref.invalidate(kycStatusProvider);
    _ref.invalidate(inAppNotificationsProvider);
    _ref.invalidate(appSettingsProvider);
    _ref.invalidate(myJobsProvider);
    _ref.invalidate(jobsSearchProvider);
    _ref.invalidate(jobsMapProvider);
    _ref.invalidate(workersSearchProvider);
    _ref.invalidate(workersMapProvider);
    _ref.invalidate(employersMapProvider);
    _ref.invalidate(promoBannersProvider);
  }
}

final authNotifierProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) => AuthNotifier(ref));
