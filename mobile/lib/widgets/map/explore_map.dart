import 'dart:math' show Point;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/api_exception.dart';
import '../../core/my_location.dart';
import '../../data/uzbekistan_regions_data.dart';
import '../../l10n/l10n_x.dart';
import 'app_map.dart';
import 'map_tiles.dart';

/// What the map asks the server for: the filters, and the visible area once the user has moved.
class MapQuery {
  const MapQuery({
    this.center,
    this.radiusDegrees,
    this.regionId,
    this.professionId,
    this.urgentOnly = false,
    this.areaSearch = false,
  });

  final LatLng? center;
  final double? radiusDegrees;
  final int? regionId;
  final int? professionId;
  final bool urgentOnly;
  final bool areaSearch;
}

/// One filter chip above the map.
class MapFilterOption {
  const MapFilterOption(this.id, this.label);

  final int id;
  final String label;
}

class ExploreMap<T> extends ConsumerStatefulWidget {
  const ExploreMap({
    super.key,
    required this.load,
    required this.idOf,
    required this.pointOf,
    required this.markerSize,
    required this.markerBuilder,
    required this.cardBuilder,
    required this.emptyText,
    this.filters = const [],
    this.showUrgentFilter = false,
    this.fallbackCenter,
    this.onItemOpen,
    this.showRegionSelector = true,
    this.initialRegionId,
    this.bottomListTitle,
    this.onViewAll,
    this.listItemBuilder,
  });

  final Future<List<T>> Function(MapQuery query) load;
  final Object Function(T item) idOf;
  final LatLng Function(T item) pointOf;
  final Size markerSize;
  final Widget Function(BuildContext context, T item, bool selected) markerBuilder;
  final Widget Function(BuildContext context, T item, String? distance) cardBuilder;
  final String emptyText;
  final List<MapFilterOption> filters;
  final bool showUrgentFilter;
  final void Function(T item)? onItemOpen;
  final bool showRegionSelector;
  final int? initialRegionId;
  final LatLng? fallbackCenter;
  final String? bottomListTitle;
  final VoidCallback? onViewAll;
  final Widget Function(BuildContext context, T item, String? distance)? listItemBuilder;

  @override
  ConsumerState<ExploreMap<T>> createState() => _ExploreMapState<T>();
}

class _ExploreMapState<T> extends ConsumerState<ExploreMap<T>> {
  final _controller = MapController();

  List<T> _items = const [];
  bool _loading = true;
  Object? _error;
  T? _selected;
  UserLocation? _me;
  bool _locating = false;
  bool _ready = false;
  bool _moved = false;
  bool _fitPending = true;
  bool _didAutoBroaden = false;
  bool _sheetExpanded = false;
  int? _professionId;
  bool _urgentOnly = false;

  UzbekistanRegionGeo? _selectedRegion;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialRegionId != null) {
      _selectedRegion = uzbekistanRegionsGeo.where((r) => r.id == widget.initialRegionId).firstOrNull;
    }
    quietUserLocation().then((me) {
      if (!mounted || me == null) return;
      setState(() => _me = me);
      if (_ready && !_loading && _items.isEmpty && _selectedRegion == null) {
        _controller.move(me.point, 12);
      }
    });
    _reload(area: false, notify: false);
  }

  void _selectRegion(UzbekistanRegionGeo? region) {
    setState(() {
      _selectedRegion = region;
      _moved = false;
      _selected = null;
    });
    if (_ready && region != null) {
      _controller.move(region.center, region.defaultZoom);
    }
    _fitPending = true;
    _reload(area: false, notify: false);
  }

  Future<void> _reload({required bool area, bool notify = true}) async {
    final generation = ++_generation;
    final camera = _ready ? _controller.camera : null;
    final region = _selectedRegion;
    if (notify) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final items = await widget.load(MapQuery(
        center: area ? camera?.center : (region?.center ?? camera?.center),
        radiusDegrees: area && camera != null
            ? visibleRadiusDegrees(camera)
            : (region != null ? region.radiusKm / 111.0 : null),
        regionId: area ? null : region?.id,
        professionId: _professionId,
        urgentOnly: _urgentOnly,
        areaSearch: area,
      ));
      if (!mounted || generation != _generation) return;

      // If the user's initial region has 0 geo items on first load, broaden automatically
      // to all of Uzbekistan so the map immediately shows real results.
      if (!_didAutoBroaden && !area && region != null && items.isEmpty) {
        _didAutoBroaden = true;
        setState(() => _selectedRegion = null);
        _fitPending = true;
        await _reload(area: false);
        return;
      }

      setState(() {
        _items = items;
        _loading = false;
        _moved = false;
        final keep = _selected;
        _selected = keep != null && items.any((i) => widget.idOf(i) == widget.idOf(keep)) ? keep : null;
        if (!area) _fitPending = true;
      });
      _fitIfNeeded();
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  void _fitIfNeeded() {
    if (!_ready || !_fitPending || _loading) return;
    _fitPending = false;
    final region = _selectedRegion;
    final points = _items.map(widget.pointOf).toList();
    final hasSpread = points.length > 1 &&
        points.any((p) =>
            (p.latitude - points.first.latitude).abs() > 1e-6 ||
            (p.longitude - points.first.longitude).abs() > 1e-6);
    if (points.isEmpty) {
      if (region != null) {
        _controller.move(region.center, region.defaultZoom);
      } else {
        _controller.move(
          _me?.point ?? widget.fallbackCenter ?? uzbekistanCenter,
          _me != null || widget.fallbackCenter != null ? 11 : 5.6,
        );
      }
    } else if (!hasSpread) {
      _controller.move(points.first, 13.5);
    } else {
      _controller.fitCamera(CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.fromLTRB(48, 120, 48, 220),
        maxZoom: 14.5,
      ));
    }
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final me = await requestUserLocation(context);
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (me != null) _me = me;
    });
    if (me != null && _ready) {
      _controller.move(me.point, 14);
      setState(() => _moved = true);
    }
  }

  void _select(T item) {
    setState(() => _selected = item);
    if (!_ready) return;
    final camera = _controller.camera;
    final target = widget.pointOf(item);
    final zoom = camera.zoom < 12.5 ? 12.5 : camera.zoom;
    final pixel = camera.project(target, zoom);
    _controller.move(camera.unproject(Point(pixel.x, pixel.y + 85), zoom), zoom);
  }

  String? _distanceTo(T item) {
    final me = _me;
    if (me == null) return null;
    return formatDistance(context, distanceBetween(me.point, widget.pointOf(item)));
  }

  void _openMapTypeSheet() {
    final current = ref.read(mapStyleProvider);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'Xarita turi',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 8),
              for (final opt in MapStyleOption.values)
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Icon(
                    opt == MapStyleOption.satellite
                        ? Icons.satellite_alt_rounded
                        : opt == MapStyleOption.osm
                            ? Icons.map_outlined
                            : Icons.layers_outlined,
                    color: current == opt ? const Color(0xFF0B4DBB) : null,
                  ),
                  title: Text(
                    opt.label,
                    style: TextStyle(
                      fontWeight: current == opt ? FontWeight.w700 : FontWeight.w500,
                      color: current == opt ? const Color(0xFF0B4DBB) : null,
                    ),
                  ),
                  trailing: current == opt ? const Icon(Icons.check_circle, color: Color(0xFF0B4DBB)) : null,
                  onTap: () {
                    ref.read(mapStyleProvider.notifier).state = opt;
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selected = _selected;
    final hasFilters = widget.filters.isNotEmpty || widget.showUrgentFilter;
    final showBottomSheet = selected == null &&
        _error == null &&
        widget.bottomListTitle != null &&
        widget.listItemBuilder != null &&
        _items.isNotEmpty;
    final sheetHeight = showBottomSheet ? (_sheetExpanded ? 290.0 : 185.0) : 0.0;

    final markers = [
      for (final item in _items)
        Marker(
          key: ValueKey(widget.idOf(item)),
          point: widget.pointOf(item),
          width: widget.markerSize.width,
          height: widget.markerSize.height,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () {
              final isAlreadySelected = selected != null && widget.idOf(selected) == widget.idOf(item);
              if (isAlreadySelected && widget.onItemOpen != null) {
                widget.onItemOpen!(item);
              } else {
                _select(item);
              }
            },
            child: widget.markerBuilder(
              context,
              item,
              selected != null && widget.idOf(selected) == widget.idOf(item),
            ),
          ),
        ),
    ];

    return Stack(
      children: [
        AppMap(
          controller: _controller,
          myLocation: _me,
          attributionPadding: EdgeInsets.only(
            bottom: (showBottomSheet ? sheetHeight + 4 : 4) + MediaQuery.paddingOf(context).bottom,
            right: 6,
          ),
          onMapReady: () {
            _ready = true;
            _fitIfNeeded();
          },
          onTap: (_, tapPoint) {
            if (_selected != null) {
              setState(() => _selected = null);
              return;
            }
            final tappedRegion = findRegionAtPoint(tapPoint);
            if (tappedRegion != null) {
              _selectRegion(tappedRegion);
            }
          },
          onPositionChanged: (camera, hasGesture) {
            if (hasGesture && !_moved && !_loading) setState(() => _moved = true);
          },
          layers: [
            PolygonLayer(
              polygons: [
                for (final r in uzbekistanRegionsGeo)
                  for (final ring in r.polygons)
                    Polygon(
                      points: ring,
                      color: _selectedRegion?.id == r.id
                          ? const Color(0xFF0B4DBB).withValues(alpha: 0.14)
                          : const Color(0xFF0B4DBB).withValues(alpha: 0.02),
                      borderColor: _selectedRegion?.id == r.id
                          ? const Color(0xFF0B4DBB)
                          : const Color(0xFF0B4DBB).withValues(alpha: 0.35),
                      borderStrokeWidth: _selectedRegion?.id == r.id ? 2.5 : 1.0,
                    ),
              ],
            ),
            MarkerLayer(
              markers: [
                for (final r in uzbekistanRegionsGeo)
                  Marker(
                    point: r.center,
                    width: 96,
                    height: 26,
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () => _selectRegion(r),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _selectedRegion?.id == r.id
                              ? const Color(0xFF0B4DBB)
                              : cs.surface.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _selectedRegion?.id == r.id
                                ? const Color(0xFF0B4DBB)
                                : const Color(0xFF0B4DBB).withValues(alpha: 0.3),
                          ),
                          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 1))],
                        ),
                        child: Text(
                          r.shortName,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _selectedRegion?.id == r.id ? Colors.white : cs.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            MarkerClusterLayerWidget(
              options: MarkerClusterLayerOptions(
                markers: markers,
                maxClusterRadius: 55,
                disableClusteringAtZoom: 15,
                size: const Size(46, 46),
                computeSize: (m) => ClusterBubble.sizeFor(m.length),
                alignment: Alignment.center,
                padding: const EdgeInsets.fromLTRB(48, 130, 48, 220),
                maxZoom: 15,
                showPolygon: false,
                spiderfyCircleRadius: 56,
                markerChildBehavior: true,
                builder: (context, group) => ClusterBubble(count: group.length),
              ),
            ),
          ],
        ),

        // Top filter chips
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.showRegionSelector)
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    children: [
                      _MapChip(
                        label: 'Barcha hududlar',
                        icon: Icons.public_rounded,
                        selected: _selectedRegion == null,
                        onTap: () => _selectRegion(null),
                      ),
                      for (final r in uzbekistanRegionsGeo)
                        _MapChip(
                          label: r.shortName,
                          icon: Icons.location_on_outlined,
                          selected: _selectedRegion?.id == r.id,
                          onTap: () => _selectRegion(_selectedRegion?.id == r.id ? null : r),
                        ),
                    ],
                  ),
                ),
              if (hasFilters) ...[
                const SizedBox(height: 4),
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                    children: [
                      if (widget.showUrgentFilter)
                        _MapChip(
                          label: 'Faqat shoshilinch',
                          icon: Icons.bolt_rounded,
                          selected: _urgentOnly,
                          color: cs.error,
                          onTap: () {
                            setState(() => _urgentOnly = !_urgentOnly);
                            _reload(area: false);
                          },
                        ),
                      if (widget.filters.isNotEmpty)
                        _MapChip(
                          label: context.l10n.allFilterOption,
                          selected: _professionId == null,
                          onTap: () {
                            if (_professionId == null) return;
                            setState(() => _professionId = null);
                            _reload(area: false);
                          },
                        ),
                      for (final f in widget.filters)
                        _MapChip(
                          label: f.label,
                          selected: _professionId == f.id,
                          onTap: () {
                            setState(() => _professionId = _professionId == f.id ? null : f.id);
                            _reload(area: false);
                          },
                        ),
                    ],
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _moved
                      ? Center(
                          key: const ValueKey('area'),
                          child: SearchAreaButton(onPressed: () => _reload(area: true), loading: _loading),
                        )
                      : (!_loading && _error == null && _items.isNotEmpty)
                          ? _CountPill(key: const ValueKey('count'), text: context.l10n.mapResultsCount(_items.length))
                          : (!_loading && _error == null && _items.isEmpty)
                              ? _CountPill(key: const ValueKey('empty_top'), text: widget.emptyText)
                              : const SizedBox.shrink(key: ValueKey('none')),
                ),
              ),
            ],
          ),
        ),

        if (_loading && !_moved)
          const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator(minHeight: 2.5)),

        // Bottom-left "Xarita turi" switcher button
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: 12,
          bottom: (selected != null ? 195 : (showBottomSheet ? sheetHeight + 12 : 24)) +
              MediaQuery.paddingOf(context).bottom,
          child: Material(
            color: isDark ? const Color(0xFF1A1F29) : Colors.white,
            elevation: 3,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: _openMapTypeSheet,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.layers_outlined, size: 17, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                    const SizedBox(width: 6),
                    Text(
                      'Xarita turi',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.keyboard_arrow_down_rounded,
                        size: 18, color: isDark ? Colors.white70 : const Color(0xFF475569)),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Zoom + GPS controls on right
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          right: 12,
          bottom: (selected != null ? 195 : (showBottomSheet ? sheetHeight + 12 : 24)) +
              MediaQuery.paddingOf(context).bottom,
          child: MapControls(controller: _controller, onLocate: _locate, locating: _locating),
        ),

        // Selected card or Error banner
        if (selected != null || _error != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 20 + MediaQuery.paddingOf(context).bottom,
            child: selected != null
                ? KeyedSubtree(
                    key: ValueKey(widget.idOf(selected)),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        widget.cardBuilder(context, selected, _distanceTo(selected)),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Material(
                            color: cs.surface.withValues(alpha: 0.94),
                            elevation: 2,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => setState(() => _selected = null),
                              child: Padding(
                                padding: const EdgeInsets.all(5),
                                child: Icon(Icons.close_rounded, size: 18, color: cs.onSurfaceVariant),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : _NoticeCard(
                    key: const ValueKey('error'),
                    icon: Icons.wifi_off_rounded,
                    text: _error is ApiException ? (_error as ApiException).message : context.l10n.locationUnavailable,
                    action: context.l10n.retryAction,
                    onAction: () => _reload(area: false),
                  ),
          ),

        // Bottom Sheet List ("Yaqin atrofdagi ...")
        if (showBottomSheet)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              height: sheetHeight + MediaQuery.paddingOf(context).bottom,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141820) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.10),
                    blurRadius: 18,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _sheetExpanded = !_sheetExpanded),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
                        child: Column(
                          children: [
                            Container(
                              width: 36,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.bottomListTitle!,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                if (widget.onViewAll != null)
                                  TextButton(
                                    onPressed: widget.onViewAll,
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFF0B4DBB),
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text("Barchasini ko'rish",
                                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                                        SizedBox(width: 2),
                                        Icon(Icons.arrow_forward_rounded, size: 15),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final item = _items[i];
                          return GestureDetector(
                            onTap: () => _select(item),
                            child: widget.listItemBuilder!(ctx, item, _distanceTo(item)),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MapChip extends StatelessWidget {
  const _MapChip({required this.label, required this.selected, required this.onTap, this.icon, this.color});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = color ?? const Color(0xFF0B4DBB);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? accent : cs.surface,
        elevation: 2,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: selected ? Colors.white : accent),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: selected ? Colors.white : cs.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cs.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({super.key, required this.icon, required this.text, this.action, this.onAction});

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(
          children: [
            Icon(icon, color: cs.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: TextStyle(color: cs.onSurfaceVariant, height: 1.3))),
            if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
          ],
        ),
      ),
    );
  }
}

class MapItemCard extends StatelessWidget {
  const MapItemCard({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.facts = const [],
    required this.actionLabel,
    required this.onAction,
    this.onTap,
    this.onClose,
    this.badges = const [],
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final List<Widget> badges;
  final List<MapFact> facts;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback? onTap;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 6,
      shadowColor: Colors.black38,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Stack(
        children: [
          InkWell(
            onTap: onTap ?? onAction,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      leading,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 28),
                              child: Text(title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.25)),
                            ),
                            if (subtitle != null && subtitle!.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(subtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                            ],
                            if (badges.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(spacing: 6, runSpacing: 6, children: badges),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [for (final f in facts) f],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: onAction,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0B4DBB),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          minimumSize: const Size(0, 38),
                        ),
                        child: Text(actionLabel),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (onClose != null)
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                icon: Icon(Icons.close_rounded, color: cs.onSurfaceVariant),
                tooltip: 'Yopish',
                onPressed: onClose,
              ),
            ),
        ],
      ),
    );
  }
}

class MapFact extends StatelessWidget {
  const MapFact({super.key, required this.icon, required this.text, this.strong = false});

  final IconData icon;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = strong ? const Color(0xFF0B4DBB) : cs.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(text,
            style: TextStyle(fontSize: 12.5, color: color, fontWeight: strong ? FontWeight.w700 : FontWeight.w500)),
      ],
    );
  }
}
