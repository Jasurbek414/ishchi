import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../core/api_config.dart';
import '../../models/job.dart';
import '../../screens/location_picker_screen.dart';
import '../../state/location_providers.dart';
import '../../state/profession_providers.dart';
import '../map/location_preview.dart';
import 'job_form_common.dart';

class JobStepDetails extends ConsumerWidget {
  const JobStepDetails({
    super.key,
    required this.titleController,
    required this.descriptionController,
    required this.professionId,
    required this.regionId,
    required this.districtId,
    required this.location,
    required this.existingImages,
    required this.pendingImages,
    required this.removingImageIds,
    required this.onProfessionChanged,
    required this.onLocationRegionDistrictChanged,
    required this.onMapLocationChanged,
    required this.onPickImages,
    required this.onRemoveExistingImage,
    required this.onRemovePendingImage,
  });

  final TextEditingController titleController;
  final TextEditingController descriptionController;
  final int? professionId;
  final int? regionId;
  final int? districtId;
  final LatLng? location;
  final List<JobImage> existingImages;
  final List<XFile> pendingImages;
  final Set<int> removingImageIds;
  final ValueChanged<int?> onProfessionChanged;
  final void Function(int? regionId, int? districtId) onLocationRegionDistrictChanged;
  final ValueChanged<LatLng?> onMapLocationChanged;
  final VoidCallback onPickImages;
  final ValueChanged<JobImage> onRemoveExistingImage;
  final ValueChanged<XFile> onRemovePendingImage;

  static const int maxPhotos = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final professionsAsync = ref.watch(professionsProvider);
    final regionsAsync = ref.watch(regionsProvider);
    final totalPhotos = existingImages.length + pendingImages.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card 1: Asosiy ma'lumotlar + Hudud + Xarita
        JobFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const JobFormSectionHeader(
                icon: PhosphorIconsFill.briefcase,
                title: "Asosiy ma'lumotlar",
              ),
              const SizedBox(height: 14),
              const JobFieldLabel('Ish nomi', requiredField: true),
              TextField(
                controller: titleController,
                maxLength: 160,
                textInputAction: TextInputAction.next,
                decoration: jobFieldDecoration(
                  context,
                  hintText: 'Masalan: Elektrik ustasi kerak',
                  prefixIcon: PhosphorIconsRegular.briefcase,
                ).copyWith(counterText: ''),
              ),
              const SizedBox(height: 12),
              const JobFieldLabel('Ish tavsifi', requiredField: true),
              StatefulBuilder(
                builder: (context, setLocalState) {
                  return TextField(
                    controller: descriptionController,
                    maxLines: 4,
                    maxLength: 2000,
                    onChanged: (_) => setLocalState(() {}),
                    decoration: jobFieldDecoration(
                      context,
                      hintText: 'Ish haqida batafsil yozing: nimalar bajarilishi kerak, talablar va boshqalar...',
                      prefixIcon: PhosphorIconsRegular.note,
                    ).copyWith(
                      counterText: '${descriptionController.text.length} / 2000',
                      counterStyle: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white54 : const Color(0xFF64748B),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              const JobFieldLabel('Kasb (toifa)', requiredField: true),
              professionsAsync.when(
                data: (professions) => DropdownButtonFormField<int>(
                  value: professions.any((p) => p.id == professionId) ? professionId : null,
                  isExpanded: true,
                  decoration: jobFieldDecoration(
                    context,
                    hintText: 'Tanlang',
                    prefixIcon: PhosphorIconsRegular.stack,
                  ),
                  items: professions
                      .map((p) => DropdownMenuItem<int>(
                            value: p.id,
                            child: Text(p.name, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: onProfessionChanged,
                ),
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Kasblarni yuklashda xatolik: $e'),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const JobFieldLabel('Viloyat', requiredField: true),
                        regionsAsync.when(
                          data: (regions) => DropdownButtonFormField<int>(
                            value: regions.any((r) => r.id == regionId) ? regionId : null,
                            isExpanded: true,
                            decoration: jobFieldDecoration(
                              context,
                              hintText: 'Tanlang',
                              prefixIcon: PhosphorIconsRegular.mapPin,
                            ),
                            items: regions
                                .map((r) => DropdownMenuItem<int>(
                                      value: r.id,
                                      child: Text(r.name, overflow: TextOverflow.ellipsis),
                                    ))
                                .toList(),
                            onChanged: (v) => onLocationRegionDistrictChanged(v, null),
                          ),
                          loading: () => const LinearProgressIndicator(),
                          error: (e, _) => Text('$e'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const JobFieldLabel('Tuman / shahar', requiredField: true),
                        if (regionId == null)
                          InputDecorator(
                            decoration: jobFieldDecoration(
                              context,
                              hintText: 'Avval viloyat',
                            ),
                            child: Text(
                              'Avval viloyat',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
                              ),
                            ),
                          )
                        else
                          Consumer(
                            builder: (context, ref, _) {
                              final districtsAsync = ref.watch(districtsProvider(regionId!));
                              return districtsAsync.when(
                                data: (districts) => DropdownButtonFormField<int>(
                                  value: districts.any((d) => d.id == districtId) ? districtId : null,
                                  isExpanded: true,
                                  decoration: jobFieldDecoration(context, hintText: 'Tanlang'),
                                  items: districts
                                      .map((d) => DropdownMenuItem<int>(
                                            value: d.id,
                                            child: Text(d.name, overflow: TextOverflow.ellipsis),
                                          ))
                                      .toList(),
                                  onChanged: (v) => onLocationRegionDistrictChanged(regionId, v),
                                ),
                                loading: () => const LinearProgressIndicator(),
                                error: (e, _) => Text('$e'),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const JobFieldLabel('Ish joyi'),
              _MapBannerField(
                location: location,
                onChanged: onMapLocationChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Card 2: Rasmlar (ixtiyoriy)
        JobFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              JobFormSectionHeader(
                icon: PhosphorIconsRegular.image,
                title: 'Rasmlar (ixtiyoriy)',
                subtitle: "Ish joyi yoki vazifa bilan bog'liq rasmlar qo'shing (maks. $maxPhotos ta)",
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (totalPhotos < maxPhotos)
                    InkWell(
                      onTap: onPickImages,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 86,
                        height: 86,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E293B).withValues(alpha: 0.45)
                              : const Color(0xFFF3F7FE),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF3B82F6).withValues(alpha: 0.45)
                                : const Color(0xFFB8CEFA),
                            width: 1.3,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              PhosphorIconsRegular.imageSquare,
                              size: 26,
                              color: isDark ? const Color(0xFF60A5FA) : kJobFormBlue,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              "Rasm qo'shish",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isDark ? const Color(0xFF93C5FD) : kJobFormBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  for (final img in existingImages)
                    _PhotoPreviewTile(
                      loading: removingImageIds.contains(img.id),
                      onRemove: () => onRemoveExistingImage(img),
                      child: CachedNetworkImage(
                        imageUrl: ApiConfig.resolveMediaUrl(img.url),
                        width: 86,
                        height: 86,
                        fit: BoxFit.cover,
                      ),
                    ),
                  for (final file in pendingImages)
                    _PhotoPreviewTile(
                      onRemove: () => onRemovePendingImage(file),
                      child: Image.file(
                        File(file.path),
                        width: 86,
                        height: 86,
                        fit: BoxFit.cover,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapBannerField extends StatelessWidget {
  const _MapBannerField({
    required this.location,
    required this.onChanged,
  });

  final LatLng? location;
  final ValueChanged<LatLng?> onChanged;

  Future<void> _openPicker(BuildContext context) async {
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: location)),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (location == null) {
      return InkWell(
        onTap: () => _openPicker(context),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              colors: isDark
                  ? [const Color(0xFF1C2331), const Color(0xFF1E2B42)]
                  : [const Color(0xFFF6F8FC), const Color(0xFFEAF1FC)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            border: Border.all(
              color: isDark ? Colors.white12 : const Color(0xFFE1E9F5),
            ),
          ),
          child: Row(
            children: [
              Icon(
                PhosphorIconsRegular.mapPin,
                size: 19,
                color: isDark ? const Color(0xFF60A5FA) : kJobFormBlue,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Xaritadan belgilash (ixtiyoriy)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                  ),
                ),
              ),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: kJobFormBlue.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.location_on_rounded, size: 17, color: kJobFormBlue),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: isDark ? Colors.white54 : const Color(0xFF475569),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFDBE4F2),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          LocationPreview(
            point: location!,
            height: 115,
            onTap: () => _openPicker(context),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(
              children: [
                const Icon(PhosphorIconsFill.mapPin, color: kJobFormBlue, size: 18),
                const SizedBox(width: 8),
                Expanded(child: PlaceText(point: location!)),
                IconButton(
                  tooltip: "O'zgartirish",
                  icon: const Icon(Icons.edit_location_alt_outlined, size: 20),
                  onPressed: () => _openPicker(context),
                ),
                IconButton(
                  tooltip: "O'chirish",
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => onChanged(null),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoPreviewTile extends StatelessWidget {
  const _PhotoPreviewTile({
    required this.child,
    required this.onRemove,
    this.loading = false,
  });

  final Widget child;
  final VoidCallback onRemove;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 86,
      height: 86,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: child,
          ),
          if (loading)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.black45,
                ),
                child: const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  ),
                ),
              ),
            )
          else
            Positioned(
              top: -5,
              right: -5,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: const Icon(Icons.close_rounded, size: 13, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
