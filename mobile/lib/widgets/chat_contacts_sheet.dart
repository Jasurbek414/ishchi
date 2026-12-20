import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/chat_models.dart';
import '../state/core_providers.dart';
import 'chat_peer_profile_sheet.dart';
import 'user_avatar.dart';

/// Device phonebook contact paired with optional matched Ishchi account.
class DevicePhoneContact {
  const DevicePhoneContact({
    required this.displayName,
    required this.phones,
    this.matchedUser,
  });

  final String displayName;
  final List<String> phones;
  final ChatContact? matchedUser;
}

/// Telegram-style 2-tab modal sheet:
/// Tab 0: `@nick` / telefon / ism bo'yicha qidiruv
/// Tab 1: Telefon kontaktlari (Ishchi'da bor foydalanuvchilar + taklif qilish)
class ChatContactsSheet extends ConsumerStatefulWidget {
  const ChatContactsSheet({
    super.key,
    required this.onPickContact,
    this.initialTab = 0,
  });

  final Future<void> Function(ChatContact contact) onPickContact;
  final int initialTab;

  @override
  ConsumerState<ChatContactsSheet> createState() => _ChatContactsSheetState();
}

class _ChatContactsSheetState extends ConsumerState<ChatContactsSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchCtrl = TextEditingController();
  final _contactFilterCtrl = TextEditingController();

  // Tab 0 state (Global Search)
  List<ChatContact> _searchResults = const [];
  bool _searching = false;
  int _searchSeq = 0;

  // Tab 1 state (Phone Contacts)
  bool _disclosureAccepted = false;
  bool _contactsLoading = false;
  bool _contactsLoadedOnce = false;
  bool _permissionDenied = false;
  String? _contactsError;
  List<DevicePhoneContact> _registeredContacts = const [];
  List<DevicePhoneContact> _unregisteredContacts = const [];

  @override
  void initState() {
    super.initState();
    _disclosureAccepted = ref.read(sharedPreferencesProvider).getBool('contacts_disclosure_accepted') ?? false;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _tabController.addListener(() {
      if (_tabController.index == 1 && _disclosureAccepted && !_contactsLoadedOnce && !_contactsLoading) {
        _loadPhoneContacts();
      }
      if (mounted) setState(() {});
    });
    _loadSearch('');
    if (_tabController.index == 1 && _disclosureAccepted) {
      _loadPhoneContacts();
    }
  }

  Future<void> _acceptDisclosureAndLoad() async {
    await ref.read(sharedPreferencesProvider).setBool('contacts_disclosure_accepted', true);
    if (!mounted) return;
    setState(() => _disclosureAccepted = true);
    await _loadPhoneContacts();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _contactFilterCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSearch(String query) async {
    final seq = ++_searchSeq;
    setState(() => _searching = true);
    try {
      final list = await ref.read(chatRepositoryProvider).searchContacts(query);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _searchResults = list;
        _searching = false;
      });
    } catch (_) {
      if (!mounted || seq != _searchSeq) return;
      setState(() => _searching = false);
    }
  }

  String _digitsOnly(String raw) => raw.replaceAll(RegExp(r'\D+'), '');

  String _canonicalUzDigits(String raw) {
    final d = _digitsOnly(raw);
    if (d.length == 9) return '998$d';
    if (d.length == 10 && d.startsWith('0')) return '998${d.substring(1)}';
    return d;
  }

  Future<void> _loadPhoneContacts() async {
    setState(() {
      _contactsLoading = true;
      _permissionDenied = false;
      _contactsError = null;
    });

    try {
      final permStatus = await FlutterContacts.permissions.request(PermissionType.read);
      final granted = permStatus == PermissionStatus.granted ||
          permStatus == PermissionStatus.limited;
      if (!mounted) return;
      if (!granted) {
        setState(() {
          _permissionDenied = true;
          _contactsLoading = false;
          _contactsLoadedOnce = true;
        });
        return;
      }

      final contacts = await FlutterContacts.getAll(
        properties: {ContactProperty.name, ContactProperty.phone},
      );
      if (!mounted) return;

      final phonePool = <String>{};
      final rawEntries = <DevicePhoneContact>[];
      for (final c in contacts) {
        final nums = <String>[];
        for (final p in c.phones) {
          final raw = p.number.trim();
          if (raw.isNotEmpty) {
            nums.add(raw);
            phonePool.add(raw);
          }
        }
        if (nums.isEmpty) continue;
        final display = (c.displayName ?? '').trim();
        final name = display.isNotEmpty ? display : nums.first;
        rawEntries.add(DevicePhoneContact(displayName: name, phones: nums));
      }

      final matchedList = phonePool.isEmpty
          ? const <ChatContact>[]
          : await ref.read(chatRepositoryProvider).matchContacts(phonePool.take(400).toList());
      if (!mounted) return;

      final byCanonPhone = <String, ChatContact>{};
      for (final m in matchedList) {
        final key = _canonicalUzDigits(m.phone);
        if (key.isNotEmpty) byCanonPhone[key] = m;
        final rawDigits = _digitsOnly(m.phone);
        if (rawDigits.isNotEmpty) byCanonPhone[rawDigits] = m;
      }

      final reg = <DevicePhoneContact>[];
      final seenRegUserIds = <int>{};
      final unreg = <DevicePhoneContact>[];

      for (final entry in rawEntries) {
        ChatContact? hit;
        for (final p in entry.phones) {
          final c1 = _canonicalUzDigits(p);
          final c2 = _digitsOnly(p);
          hit = byCanonPhone[c1] ?? byCanonPhone[c2];
          if (hit != null) break;
        }
        if (hit != null) {
          if (seenRegUserIds.add(hit.userId)) {
            reg.add(DevicePhoneContact(
              displayName: entry.displayName,
              phones: entry.phones,
              matchedUser: hit,
            ));
          }
        } else {
          unreg.add(entry);
        }
      }

      reg.sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
      unreg.sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));

      setState(() {
        _registeredContacts = reg;
        _unregisteredContacts = unreg;
        _contactsLoading = false;
        _contactsLoadedOnce = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _contactsError = '$e';
        _contactsLoading = false;
        _contactsLoadedOnce = true;
      });
    }
  }

  Future<void> _openProfile(ChatContact contact) async {
    await showChatPeerProfileSheet(
      context,
      ref,
      userId: contact.userId,
      fallbackName: contact.fullName,
      fallbackAvatarUrl: contact.avatarUrl,
    );
  }

  Future<void> _startChat(ChatContact contact) async {
    Navigator.pop(context);
    await widget.onPickContact(contact);
  }

  Future<void> _inviteBySms(String phone, String name) async {
    const text = "Salom! Ishchi ilovasida ro'yxatdan o'ting va buyurtmalar toping: https://uzbishchi.uz";
    final uri = Uri(
      scheme: 'sms',
      path: phone,
      queryParameters: <String, String>{'body': text},
    );
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        return;
      }
    } catch (_) {}
    await Clipboard.setData(const ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name uchun taklif matni nusxalandi')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, scrollCtrl) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Yangi suhbat va kontaktlar',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: const Color(0xFF0B4DBB),
                  borderRadius: BorderRadius.circular(10),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: Colors.white,
                unselectedLabelColor: isDark ? Colors.white70 : const Color(0xFF475569),
                labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                padding: const EdgeInsets.all(3),
                tabs: const [
                  Tab(text: '@nick / tel qidirish'),
                  Tab(text: 'Telefon kontaktlari'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildGlobalSearchTab(isDark, _tabController.index == 0 ? scrollCtrl : null),
                _buildPhoneContactsTab(isDark, _tabController.index == 1 ? scrollCtrl : null),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlobalSearchTab(bool isDark, ScrollController? scrollCtrl) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => _loadSearch(v.trim()),
            decoration: InputDecoration(
              hintText: '@nick, telefon (+998...) yoki ism yozing',
              prefixIcon: const Icon(PhosphorIconsRegular.magnifyingGlass),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(PhosphorIconsRegular.xCircle),
                      onPressed: () {
                        _searchCtrl.clear();
                        _loadSearch('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_searching) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: _searchResults.isEmpty && !_searching
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '@nick yoki telefon raqami bo\'yicha foydalanuvchi topilmadi',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                    ),
                  ),
                )
              : ListView.builder(
                  controller: scrollCtrl,
                  itemCount: _searchResults.length,
                  itemBuilder: (_, i) {
                    final c = _searchResults[i];
                    return _ContactRowTile(
                      contact: c,
                      isDark: isDark,
                      onViewProfile: () => _openProfile(c),
                      onMessage: () => _startChat(c),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildPhoneContactsTab(bool isDark, ScrollController? scrollCtrl) {
    if (!_disclosureAccepted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B4DBB).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(PhosphorIconsRegular.addressBook, size: 30, color: Color(0xFF0B4DBB)),
              ),
              const SizedBox(height: 14),
              const Text(
                'Kontaktlardan foydalanish roziligi',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                "Ishchi ilovasi telefon kontaktlaringizdagi raqamlarni server bilan vaqtincha solishtirib, ilovada ro'yxatdan o'tgan tanishlaringizni topish va suhbat boshlash uchun foydalanadi. Kontaktlaringiz uchinchi shaxslarga uzatilmaydi.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () => _tabController.animateTo(0),
                    child: const Text('Bekor qilish'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0B4DBB)),
                    onPressed: _acceptDisclosureAndLoad,
                    child: const Text('Roziman, davom etish'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (_contactsLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Telefon kontaktlari tekshirilmoqda...'),
          ],
        ),
      );
    }

    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(PhosphorIconsRegular.addressBook, size: 52, color: Color(0xFF0B4DBB)),
              const SizedBox(height: 12),
              const Text(
                'Kontaktlarga ruxsat kerak',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Telefon daftaringizdagi tanishlaringiz Ishchi ilovasida borligini ko\'rish va ularga yozish uchun kontaktlarga ruxsat bering.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0B4DBB),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  final permStatus = await FlutterContacts.permissions.request(PermissionType.read);
                  final granted = permStatus == PermissionStatus.granted ||
                      permStatus == PermissionStatus.limited;
                  if (granted) {
                    await _loadPhoneContacts();
                  } else {
                    await Geolocator.openAppSettings();
                  }
                },
                icon: const Icon(PhosphorIconsRegular.checkCircle, size: 18),
                label: const Text('Ruxsat berish'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => Geolocator.openAppSettings(),
                icon: const Icon(Icons.settings_outlined, size: 16),
                label: const Text('Ilova sozlamalarini ochish'),
              ),
            ],
          ),
        ),
      );
    }

    if (_contactsError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_contactsError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _loadPhoneContacts, child: const Text('Qayta urinish')),
            ],
          ),
        ),
      );
    }

    final filter = _contactFilterCtrl.text.trim().toLowerCase();
    final filteredReg = filter.isEmpty
        ? _registeredContacts
        : _registeredContacts.where((e) {
            final u = e.matchedUser!;
            return e.displayName.toLowerCase().contains(filter) ||
                u.fullName.toLowerCase().contains(filter) ||
                (u.username ?? '').toLowerCase().contains(filter) ||
                e.phones.any((p) => p.toLowerCase().contains(filter));
          }).toList();
    final filteredUnreg = filter.isEmpty
        ? _unregisteredContacts
        : _unregisteredContacts.where((e) {
            return e.displayName.toLowerCase().contains(filter) ||
                e.phones.any((p) => p.toLowerCase().contains(filter));
          }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _contactFilterCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Kontaktlardan qidirish...',
              prefixIcon: const Icon(PhosphorIconsRegular.magnifyingGlass),
              suffixIcon: IconButton(
                icon: const Icon(PhosphorIconsRegular.arrowsClockwise),
                tooltip: 'Yangilash',
                onPressed: _loadPhoneContacts,
              ),
              filled: true,
              fillColor: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: filteredReg.isEmpty && filteredUnreg.isEmpty
              ? Center(
                  child: Text(
                    'Mos kontakt topilmadi',
                    style: TextStyle(color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                  ),
                )
              : ListView(
                  controller: scrollCtrl,
                  children: [
                    if (filteredReg.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                        child: Text(
                          'Ishchi\'dagi kontaktlar (${filteredReg.length})',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0B4DBB),
                          ),
                        ),
                      ),
                      for (final entry in filteredReg)
                        _ContactRowTile(
                          contact: entry.matchedUser!,
                          phonebookLabel: entry.displayName,
                          isDark: isDark,
                          onViewProfile: () => _openProfile(entry.matchedUser!),
                          onMessage: () => _startChat(entry.matchedUser!),
                        ),
                    ],
                    if (filteredUnreg.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(
                          'Ilovada yo\'q kontaktlar (${filteredUnreg.length})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white54 : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                      for (final entry in filteredUnreg.take(80))
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                            child: Text(
                              entry.displayName.isNotEmpty ? entry.displayName[0].toUpperCase() : '?',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white70 : const Color(0xFF475569),
                              ),
                            ),
                          ),
                          title: Text(
                            entry.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                          ),
                          subtitle: Text(
                            entry.phones.first,
                            style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white54 : const Color(0xFF64748B)),
                          ),
                          trailing: TextButton(
                            onPressed: () => _inviteBySms(entry.phones.first, entry.displayName),
                            child: const Text('Taklif qilish'),
                          ),
                        ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _ContactRowTile extends StatelessWidget {
  const _ContactRowTile({
    required this.contact,
    required this.isDark,
    required this.onViewProfile,
    required this.onMessage,
    this.phonebookLabel,
  });

  final ChatContact contact;
  final bool isDark;
  final VoidCallback onViewProfile;
  final VoidCallback onMessage;
  final String? phonebookLabel;

  @override
  Widget build(BuildContext context) {
    final nickText = (contact.username != null && contact.username!.isNotEmpty) ? '@${contact.username} • ' : '';
    final subParts = <String>[
      '$nickText${contact.phone}',
      if (phonebookLabel != null && phonebookLabel != contact.fullName) 'Tel: $phonebookLabel',
      if ((contact.subtitle ?? '').isNotEmpty) contact.subtitle!,
    ];

    return ListTile(
      onTap: onMessage,
      leading: GestureDetector(
        onTap: onViewProfile,
        child: Stack(
          children: [
            UserAvatar(
              url: contact.avatarUrl,
              name: contact.fullName,
              radius: 22,
            ),
            if (contact.online)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? const Color(0xFF141820) : Colors.white,
                      width: 2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      title: Text(
        contact.fullName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
      subtitle: Text(
        subParts.join(' • '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: "Profilni ko'rish",
            icon: const Icon(PhosphorIconsRegular.userCircle, size: 22, color: Color(0xFF0B4DBB)),
            onPressed: onViewProfile,
          ),
          IconButton(
            tooltip: 'Xabar yozish',
            icon: const Icon(PhosphorIconsRegular.chatText, size: 21, color: Color(0xFF0B4DBB)),
            onPressed: onMessage,
          ),
        ],
      ),
    );
  }
}
