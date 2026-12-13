import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/api_config.dart';

const _kMalePortraits = <String>[
  'assets/avatars/avatar_worker_1.png',
  'assets/avatars/avatar_electrician.png',
  'assets/avatars/avatar_mechanic.png',
  'assets/avatars/avatar_painter.png',
  'assets/avatars/avatar_businessman.png',
  'assets/avatars/avatar_young_man.png',
  'assets/avatars/avatar_driver.png',
  'assets/avatars/avatar_chef.png',
  'assets/avatars/avatar_neutral.png',
];

const _kFemalePortraits = <String>[
  'assets/avatars/avatar_businesswoman.png',
  'assets/avatars/avatar_worker_2.png',
  'assets/avatars/avatar_tailor.png',
];

const _kFemaleHints = <String>[
  'nafisa', 'nozima', 'madina', 'malika', 'zarina', 'dilnoza', 'sevara',
  'nilufar', 'gulnora', 'feruza', 'shahnoza', 'aziza', 'kamola', 'munira',
  'barno', 'nigora', 'umida', 'dildora', 'zulfiya', 'gulchehra', 'oygul',
  'lola', 'laylo', 'farida', 'saodat', 'zebo', 'gavhar', 'nodira', 'mohira',
  'shahlo', 'dilfuza', 'gulbahor', 'parizoda', 'muslima', 'soliha', 'roziya',
];

/// Deterministically picks a clean studio portrait from bundled assets when a
/// user has not yet uploaded or selected a custom profile picture.
String defaultPortraitAssetFor(String name) {
  final lower = name.trim().toLowerCase();
  var hash = 0;
  for (final code in lower.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  final words = lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final first = words.isNotEmpty ? words.first : '';
  final looksFemale = _kFemaleHints.contains(first) ||
      words.any((w) => w.endsWith('ova') || w.endsWith('eva') || w.endsWith('ovna') || w.endsWith('evna') || w.endsWith('qizi'));
  final list = looksFemale ? _kFemalePortraits : _kMalePortraits;
  return list[hash % list.length];
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.url,
    this.radius = 24,
    this.borderRadius,
  });

  final String? url;
  final String name;
  final double radius;
  final double? borderRadius;

  String? get _fullUrl {
    if (url == null || url!.trim().isEmpty) return null;
    if (url!.startsWith('http')) return url;
    final base = ApiConfig.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    return '$base$url';
  }

  bool get _isLocalPreset {
    if (url == null) return false;
    return url!.startsWith('/assets/avatars/') || url!.startsWith('assets/avatars/');
  }

  String get _localAssetPath {
    if (url == null) return '';
    if (url!.startsWith('/')) {
      return url!.substring(1);
    }
    return url!;
  }

  Widget _clip(Widget child) {
    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius!),
        child: child,
      );
    }
    return ClipOval(child: child);
  }

  Widget _buildMandatoryPortrait() {
    final size = radius * 2;
    return _clip(
      Image.asset(
        defaultPortraitAssetFor(name),
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = _fullUrl;
    if (resolvedUrl == null) {
      return _buildMandatoryPortrait();
    }

    if (_isLocalPreset) {
      return _clip(
        Image.asset(
          _localAssetPath,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return CachedNetworkImage(
              imageUrl: resolvedUrl,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              placeholder: (context, _) => _buildMandatoryPortrait(),
              errorWidget: (context, _, __) => _buildMandatoryPortrait(),
            );
          },
        ),
      );
    }

    return _clip(
      CachedNetworkImage(
        imageUrl: resolvedUrl,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        placeholder: (context, _) => _buildMandatoryPortrait(),
        errorWidget: (context, _, __) => _buildMandatoryPortrait(),
      ),
    );
  }
}
