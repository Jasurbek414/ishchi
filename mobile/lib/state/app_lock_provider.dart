import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core_providers.dart';

class AppLockState {
  const AppLockState({
    required this.initialized,
    required this.enabled,
    required this.locked,
    this.failedAttempts = 0,
    this.lockedUntil,
  });

  final bool initialized;
  final bool enabled;
  final bool locked;
  final int failedAttempts;
  final DateTime? lockedUntil;

  static const initial = AppLockState(
    initialized: false,
    enabled: false,
    locked: false,
  );

  AppLockState copyWith({
    bool? initialized,
    bool? enabled,
    bool? locked,
    int? failedAttempts,
    DateTime? lockedUntil,
    bool clearLockout = false,
  }) =>
      AppLockState(
        initialized: initialized ?? this.initialized,
        enabled: enabled ?? this.enabled,
        locked: locked ?? this.locked,
        failedAttempts: failedAttempts ?? this.failedAttempts,
        lockedUntil: clearLockout ? null : (lockedUntil ?? this.lockedUntil),
      );
}

class AppLockNotifier extends StateNotifier<AppLockState> {
  AppLockNotifier(this._ref) : super(AppLockState.initial) {
    _load();
  }

  final Ref _ref;
  DateTime? _backgroundedAt;

  Future<void> _load() async {
    try {
      final pin = await _ref.read(tokenStorageProvider).appPin;
      final hasPin = pin != null && pin.length == 4;
      state = AppLockState(
        initialized: true,
        enabled: hasPin,
        locked: hasPin,
      );
    } catch (_) {
      state = const AppLockState(initialized: true, enabled: false, locked: false);
    }
  }

  void onAppBackgrounded() {
    if (!state.enabled) return;
    _backgroundedAt = DateTime.now();
  }

  void onAppResumed() {
    if (!state.enabled) return;
    final leftAt = _backgroundedAt;
    _backgroundedAt = null;
    if (leftAt != null && DateTime.now().difference(leftAt).inSeconds >= 4) {
      state = state.copyWith(locked: true);
    }
  }

  Future<bool> verifyPin(String pin) async {
    if (state.lockedUntil != null && DateTime.now().isBefore(state.lockedUntil!)) {
      return false;
    }
    final stored = await _ref.read(tokenStorageProvider).appPin;
    if (stored == null || stored == pin) {
      state = state.copyWith(locked: false, failedAttempts: 0, clearLockout: true);
      return true;
    }
    final nextAttempts = state.failedAttempts + 1;
    state = state.copyWith(
      failedAttempts: nextAttempts,
      lockedUntil: nextAttempts >= 5 ? DateTime.now().add(const Duration(seconds: 30)) : null,
    );
    return false;
  }

  Future<void> setPin(String pin) async {
    await _ref.read(tokenStorageProvider).saveAppPin(pin);
    state = const AppLockState(initialized: true, enabled: true, locked: false);
  }

  Future<void> disablePin() async {
    await _ref.read(tokenStorageProvider).clearAppPin();
    state = const AppLockState(initialized: true, enabled: false, locked: false);
  }

  void resetOnLogout() {
    _backgroundedAt = null;
    state = const AppLockState(initialized: true, enabled: false, locked: false);
  }
}

final appLockProvider = StateNotifierProvider<AppLockNotifier, AppLockState>((ref) => AppLockNotifier(ref));
