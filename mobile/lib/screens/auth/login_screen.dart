import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../core/app_assets.dart';
import '../../l10n/l10n_x.dart';
import '../../state/app_settings_provider.dart';
import '../../state/auth_provider.dart';
import '../../widgets/language_switcher.dart';
import '../../widgets/password_field.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController(text: '+998');
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _cleanPhone(String raw) => raw.replaceAll(RegExp(r'\s+'), '').trim();

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final phone = _cleanPhone(_phoneController.text);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authNotifierProvider.notifier).login(
            phone: phone,
            password: _passwordController.text,
          );
    } on ApiException catch (e) {
      if (mounted) _handleLoginError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _handleLoginError(ApiException e) {
    final cleanPhone = _cleanPhone(_phoneController.text);
    switch (e.errorCode) {
      case 'ACCOUNT_NOT_VERIFIED':
        _showActionDialog(
          title: context.l10n.accountNotVerifiedTitle,
          message: e.message,
          actionLabel: context.l10n.getVerificationCodeAction,
          onAction: () => context.push('/otp?phone=${Uri.encodeComponent(cleanPhone)}'),
        );
        break;
      case 'ACCOUNT_BLOCKED':
        _showBlockedDialog(e.message);
        break;
      case 'NETWORK_ERROR':
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            action: SnackBarAction(label: context.l10n.retryAction, onPressed: _submit),
          ),
        );
        break;
      case 'UNKNOWN_ERROR':
        _showActionDialog(title: context.l10n.genericErrorTitle, message: e.message);
        break;
      default:
        setState(() => _error = e.message);
    }
  }

  void _showActionDialog({required String title, required String message, String? actionLabel, VoidCallback? onAction}) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(context.l10n.commonClose)),
          if (actionLabel != null && onAction != null)
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                onAction();
              },
              child: Text(actionLabel),
            ),
        ],
      ),
    );
  }

  void _showBlockedDialog(String message) {
    final settings = ref.read(appSettingsProvider).valueOrNull;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.accountBlockedTitle),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(context.l10n.commonClose)),
          if (settings?.supportPhone?.isNotEmpty == true)
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                launchUrl(Uri.parse('tel:${settings!.supportPhone}'));
              },
              child: Text(context.l10n.callSupportAction),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ref.watch(appSettingsProvider);

    final bgGradient = isDark
        ? const [Color(0xFF0F131A), Color(0xFF131B29)]
        : const [Color(0xFFF6F9FF), Color(0xFFEAF1FD)];

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: bgGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Soft decorative background circle top-right matching mockup
            Positioned(
              right: -70,
              top: 75,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B4DBB).withValues(alpha: isDark ? 0.14 : 0.08),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top header: Official Ishchi logo + Language pill
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(11),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: Image.asset(AppAssets.logo, fit: BoxFit.contain),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ishchi',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                  height: 1.05,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'Usta va xizmatlar platformasi',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const LanguageSwitcher(),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Hero banner: Welcome text on left + craftsman cutout on right
                    SizedBox(
                      height: 158,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            right: -6,
                            bottom: 0,
                            top: 0,
                            child: Image.asset(
                              AppAssets.loginHero,
                              height: 162,
                              fit: BoxFit.contain,
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 138),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.l10n.welcomeTitle,
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.6,
                                      height: 1.1,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    context.l10n.loginSubtitle,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Rounded White Card Form
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF171D28) : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isDark ? Colors.white10 : const Color(0xFFE6ECF6),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F172A).withValues(alpha: isDark ? 0.35 : 0.06),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                              decoration: InputDecoration(
                                labelText: context.l10n.phoneFieldLabel,
                                hintText: '+998 90 123 45 67',
                                prefixIcon: Icon(
                                  PhosphorIconsRegular.phone,
                                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                                ),
                                filled: true,
                                fillColor: isDark ? const Color(0xFF1F2634) : Colors.white,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFD5E0F2)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFD5E0F2)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(color: Color(0xFF0B4DBB), width: 1.8),
                                ),
                              ),
                              validator: (v) {
                                final clean = _cleanPhone(v ?? '');
                                return RegExp(r'^\+998\d{9}$').hasMatch(clean)
                                    ? null
                                    : context.l10n.phoneFormatError;
                              },
                            ),
                            const SizedBox(height: 14),
                            PasswordField(
                              controller: _passwordController,
                              labelText: context.l10n.passwordFieldLabel,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _loading ? null : _submit(),
                              validator: (v) =>
                                  (v == null || v.length < 6) ? context.l10n.passwordMinLengthError : null,
                              prefixIcon: Icon(
                                PhosphorIconsRegular.lockSimple,
                                color: isDark ? Colors.white70 : const Color(0xFF475569),
                              ),
                              decoration: InputDecoration(
                                labelText: context.l10n.passwordFieldLabel,
                                filled: true,
                                fillColor: isDark ? const Color(0xFF1F2634) : const Color(0xFFF3F6FA),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(color: Color(0xFF0B4DBB), width: 1.8),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => context.push('/forgot-password'),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF0B4DBB),
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: Text(
                                  context.l10n.forgotPasswordAction,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                ),
                              ),
                            ),
                            if (_error != null) ...[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  _error!,
                                  style: TextStyle(color: cs.error, fontSize: 13),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            ElevatedButton.icon(
                              onPressed: _loading ? null : _submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0B4DBB),
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(52),
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: _loading
                                  ? const SizedBox.shrink()
                                  : const Icon(Icons.login_rounded, size: 20, color: Colors.white),
                              label: _loading
                                  ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : Text(
                                      context.l10n.loginAction,
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                    ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Divider(
                                    color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'Yoki',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(
                                    color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Material(
                              color: isDark
                                  ? const Color(0xFF1E3A8A).withValues(alpha: 0.35)
                                  : const Color(0xFFEFF4FC),
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => context.push('/register'),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        PhosphorIconsRegular.userPlus,
                                        size: 18,
                                        color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          context.l10n.noAccountRegisterAction,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // Bottom 3 Trust Badges
                    Row(
                      children: [
                        Expanded(
                          child: _TrustFeature(
                            icon: PhosphorIconsRegular.briefcase,
                            label: 'Buyurtmalar\ntoping',
                            isDark: isDark,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 36,
                          color: isDark ? Colors.white12 : const Color(0xFFDCE5F2),
                        ),
                        Expanded(
                          child: _TrustFeature(
                            icon: PhosphorIconsRegular.shieldCheck,
                            label: 'Xavfsiz\nhamkorlik',
                            isDark: isDark,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 36,
                          color: isDark ? Colors.white12 : const Color(0xFFDCE5F2),
                        ),
                        Expanded(
                          child: _TrustFeature(
                            icon: PhosphorIconsRegular.coins,
                            label: 'Barqaror\ndaromad',
                            isDark: isDark,
                          ),
                        ),
                      ],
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
}

class _TrustFeature extends StatelessWidget {
  const _TrustFeature({
    required this.icon,
    required this.label,
    required this.isDark,
  });

  final IconData icon;
  final String label;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 24,
          color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            height: 1.25,
            color: isDark ? Colors.white70 : const Color(0xFF334155),
          ),
        ),
      ],
    );
  }
}
