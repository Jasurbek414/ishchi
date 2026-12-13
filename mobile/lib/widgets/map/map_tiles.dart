import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../state/app_settings_provider.dart';

/// Roughly the geographic centre of Uzbekistan, for maps that have nothing better to show.
const uzbekistanCenter = LatLng(41.3775, 64.5853);

/// A box around Uzbekistan with some margin. The camera's centre is kept inside it, so a stray
/// fling cannot leave the user looking at the ocean.
final uzbekistanBounds = LatLngBounds(const LatLng(35.5, 54.0), const LatLng(46.5, 75.5));

const _osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _defaultTileUrl = _osmTileUrl;
const _esriStreetTileUrl =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}';
const _satelliteTileUrl =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

const _defaultAttribution = 'OpenStreetMap';
const _defaultAttributionUrl = 'https://www.openstreetmap.org/copyright';

/// Returns null if a configured or cached tile URL is empty, points to dead keyless
/// Carto endpoints (which return "API KEY REQUIRED" tiles), or still has an unfilled `{key}`.
String? sanitizeTileUrl(String? raw) {
  final trimmed = raw?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final lower = trimmed.toLowerCase();
  if (lower.contains('basemaps.cartocdn.com') || lower.contains('{key}')) {
    return null;
  }
  return trimmed;
}

enum MapStyleOption {
  standard,
  osm,
  satellite;

  String get label => switch (this) {
        MapStyleOption.standard => 'Standart xarita',
        MapStyleOption.osm => 'Esri xarita',
        MapStyleOption.satellite => "Sun'iy yo'ldosh",
      };
}

final mapStyleProvider = StateProvider<MapStyleOption>((ref) => MapStyleOption.standard);

/// Which tiles the maps draw: the user's selected style, or admin's configured default.
class MapTiles {
  const MapTiles({required this.urlTemplate, required this.attribution, this.attributionUrl, required this.isDefault});

  final String urlTemplate;
  final String attribution;
  final String? attributionUrl;

  /// The built-in tiles have no dark variant, so they are darkened in dark mode instead.
  final bool isDefault;
}

final mapTilesProvider = Provider<MapTiles>((ref) {
  final style = ref.watch(mapStyleProvider);
  if (style == MapStyleOption.osm) {
    return const MapTiles(
      urlTemplate: _esriStreetTileUrl,
      attribution: 'Esri, OpenStreetMap',
      attributionUrl: 'https://www.esri.com',
      isDefault: true,
    );
  }
  if (style == MapStyleOption.satellite) {
    return const MapTiles(
      urlTemplate: _satelliteTileUrl,
      attribution: 'Esri World Imagery',
      attributionUrl: 'https://www.esri.com',
      isDefault: false,
    );
  }

  final settings = ref.watch(appSettingsProvider).valueOrNull;
  final custom = sanitizeTileUrl(settings?.mapTileUrl);
  if (custom == null) {
    return const MapTiles(
      urlTemplate: _defaultTileUrl,
      attribution: _defaultAttribution,
      attributionUrl: _defaultAttributionUrl,
      isDefault: true,
    );
  }
  final attribution = settings?.mapAttribution?.trim();
  return MapTiles(
    urlTemplate: custom,
    attribution: attribution == null || attribution.isEmpty ? _defaultAttribution : attribution,
    isDefault: custom == _osmTileUrl,
  );
});

/// Keeps downloaded tiles on the phone and always attaches a polite User-Agent
/// header so OSM/CARTO tile servers never reject requests with HTTP 403.
class CachedTileProvider extends TileProvider {
  CachedTileProvider()
      : super(headers: {
          'User-Agent': 'uz.ecos.ishchi.app/1.0 (+https://uzbishchi.uz)',
        });

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      CachedNetworkImageProvider(getTileUrl(coordinates, options), headers: headers);
}

TileLayer buildTileLayer(BuildContext context, MapTiles tiles) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return TileLayer(
    urlTemplate: tiles.urlTemplate,
    userAgentPackageName: 'uz.ecos.ishchi.app',
    tileProvider: CachedTileProvider(),
    maxNativeZoom: 19,
    keepBuffer: 3,
    panBuffer: 1,
    tileBuilder: dark && tiles.isDefault ? darkModeTileBuilder : null,
  );
}
