import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../core/api_exception.dart';
import '../data/profile_repository.dart';
import '../state/core_providers.dart';
import '../state/profile_provider.dart';

/// Opens a Telegram-style modal bottom sheet to set, verify, or clear `@username`.
Future<void> showUsernamePickerSheet(
  BuildContext context,
  WidgetRef ref, {
  String? initialUsername,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _UsernamePickerSheet(
      ref: ref,
      initialUsername: initialUsername,
    ),
  );
}

class _UsernamePickerSheet extends StatefulWidget {
  const _UsernamePickerSheet({
    required this.ref,
    this.initialUsername,
  });

  final WidgetRef ref;
  final String? initialUsername;

  @override
  State<_UsernamePickerSheet> createState() => _UsernamePickerSheetState();
}

class _UsernamePickerSheetState extends State<_UsernamePickerSheet> {
  late final TextEditingController _controller;
  UsernameCheckResult? _checkResult;
  bool _checking = false;
  bool _saving = false;
  int _checkSeq = 0;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialUsername ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _normalized(String raw) =>
      raw.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();

  void _onChanged(String value) {
    final nick = _normalized(value);
    final seq = ++_checkSeq;
    if (nick.isEmpty) {
      setState(() {
        _checking = false;
        _checkResult = null;
      });
      return;
    }
    setState(() => _checking = true);
    Future<void>.delayed(const Duration(milliseconds: 350), () async {
      if (!mounted || seq != _checkSeq) return;
      try {
        final res = await widget.ref.read(profileRepositoryProvider).checkUsername(nick);
        if (!mounted || seq != _checkSeq) return;
        setState(() {
          _checkResult = res;
          _checking = false;
        });
      } catch (_) {
        if (!mounted || seq != _checkSeq) return;
        setState(() => _checking = false);
      }
    });
  }

  Future<void> _save({bool clear = false}) async {
    final nick = clear ? '' : _normalized(_controller.text);
    if (!clear && nick.isNotEmpty && _checkResult != null && !_checkResult!.available) {
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.ref.read(profileProvider.notifier).updateProfile(
            username: nick.isEmpty ? null : nick,
            clearUsername: nick.isEmpty,
          );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(nick.isEmpty ? '@nick olib tashlandi' : '@$nick saqlandi'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = _normalized(_controller.text);
    final canSave = !_saving &&
        !_checking &&
        (current.isEmpty || (_checkResult == null || _checkResult!.available));

    Color statusColor = isDark ? Colors.white60 : const Color(0xFF64748B);
    String statusText = 'Lotin harflari (a-z), raqam (0-9) va _ belgisi (4-30 belgi)';
    IconData? statusIcon;

    if (current.isNotEmpty) {
      if (_checking) {
        statusText = 'Tekshirilmoqda...';
      } else if (_checkResult != null) {
        if (!_checkResult!.available) {
          statusColor = Theme.of(context).colorScheme.error;
          statusText = _checkResult!.message.isNotEmpty ? _checkResult!.message : 'Bu nick band yoki noto\'g\'ri';
          statusIcon = PhosphorIconsRegular.warningCircle;
        } else {
          statusColor = const Color(0xFF16A34A);
          statusText = _checkResult!.message.isNotEmpty ? _checkResult!.message : '@${_checkResult!.username} bo\'sh';
          statusIcon = PhosphorIconsRegular.checkCircle;
        }
      }
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(PhosphorIconsRegular.at, color: Color(0xFF0B4DBB), size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Foydalanuvchi nicki (@username)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if ((widget.initialUsername ?? '').isNotEmpty)
                TextButton(
                  onPressed: _saving ? null : () => _save(clear: true),
                  child: Text(
                    "O'chirish",
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Telegramdagidek noyob nick tanlang — boshqalar sizni @nick orqali osongina topib yozishi mumkin.',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 30,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            onChanged: _onChanged,
            onSubmitted: (_) {
              if (canSave) _save();
            },
            decoration: InputDecoration(
              labelText: 'Nick (ixtiyoriy)',
              prefixText: '@',
              hintText: 'jasurbek_usta',
              counterText: '',
              suffixIcon: _checking
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : (current.isNotEmpty
                      ? IconButton(
                          icon: const Icon(PhosphorIconsRegular.xCircle),
                          onPressed: () {
                            _controller.clear();
                            _onChanged('');
                          },
                        )
                      : null),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (statusIcon != null) ...[
                Icon(statusIcon, size: 16, color: statusColor),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  statusText,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: statusColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0B4DBB),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: canSave ? () => _save() : null,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(
                    current.isEmpty ? 'Saqlash' : '@$current sifatida saqlash',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
          ),
        ],
      ),
    );
  }
}
