import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/push_notifications.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'l10n/gen/app_localizations.dart';
import 'state/app_lock_provider.dart';
import 'state/auth_provider.dart';
import 'state/chat_provider.dart';
import 'state/core_providers.dart';
import 'state/in_app_notification_provider.dart';
import 'state/locale_provider.dart';
import 'state/push_token_provider.dart';
import 'state/theme_provider.dart';
import 'widgets/app_lock_gate.dart';

class IshchiApp extends ConsumerStatefulWidget {
  const IshchiApp({super.key});

  @override
  ConsumerState<IshchiApp> createState() => _IshchiAppState();
}

class _IshchiAppState extends ConsumerState<IshchiApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(authNotifierProvider).status == AuthStatus.authenticated) {
        ref.read(chatRealtimeProvider).connect();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isAuthed = ref.read(authNotifierProvider).status == AuthStatus.authenticated;
    if (!isAuthed) return;
    final realtime = ref.read(chatRealtimeProvider);
    switch (state) {
      case AppLifecycleState.resumed:
        realtime.connect();
        ref.read(appLockProvider.notifier).onAppResumed();
        ref.read(chatThreadsProvider.notifier).refreshSilently();
        ref.read(inAppNotificationsProvider.notifier).fetchFromBackend();
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        realtime.disconnect();
        ref.read(appLockProvider.notifier).onAppBackgrounded();
        break;
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeState = ref.watch(themeProvider);
    final language = ref.watch(localeProvider);

    ref.listen(authNotifierProvider, (previous, next) {
      if (next.status == AuthStatus.authenticated) {
        ref.read(pushTokenSyncProvider).sync();
        ref.read(chatRealtimeProvider).connect();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          PushNotifications.checkPendingNavigation();
        });
      } else if (next.status == AuthStatus.unauthenticated) {
        ref.read(chatRealtimeProvider).disconnect();
      }
    });

    return MaterialApp.router(
      title: 'Ishchi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(themeState.seedColor),
      darkTheme: AppTheme.dark(themeState.seedColor),
      themeMode: themeState.themeMode,
      locale: language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final icons = isDark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: icons,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: icons,
            systemNavigationBarDividerColor: Colors.transparent,
          ),
          child: AppLockGate(
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
