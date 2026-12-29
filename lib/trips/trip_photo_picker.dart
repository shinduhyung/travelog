import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/visit_photos.dart';

bool _photoPickerBusy = false;

/// Picks multiple photos safely, guarding against re-entrancy and permission
/// or platform exceptions.
Future<List<String>> pickTripPhotosSafely() async {
  if (_photoPickerBusy) return const [];
  _photoPickerBusy = true;
  try {
    final picked = await ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 88);
    final out = <String>[];
    for (final p in picked) {
      final kept = await keepPhoto(p);
      if (kept != null) out.add(kept.path);
    }
    return out;
  } on PlatformException catch (e) {
    debugPrint('Photo picker failed: $e');
    return const [];
  } finally {
    _photoPickerBusy = false;
  }
}

/// Picks a single photo safely, guarding against re-entrancy and permission
/// or platform exceptions.
Future<String?> pickSingleTripPhotoSafely() async {
  if (_photoPickerBusy) return null;
  _photoPickerBusy = true;
  try {
    final raw = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2000,
      imageQuality: 88,
    );
    final kept = await keepPhoto(raw);
    return kept?.path;
  } on PlatformException catch (e) {
    debugPrint('Photo picker failed: $e');
    return null;
  } finally {
    _photoPickerBusy = false;
  }
}

/// Chosen photos in a row with a tile to add more.
class TripPhotoPicker extends StatelessWidget {
  const TripPhotoPicker({
    super.key,
    required this.photos,
    required this.onAdd,
    required this.onRemove,
    this.padding = EdgeInsets.zero,
  });

  final List<String> photos;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 104,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      children: [
        for (final path in photos)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  ArtImage(
                    [?TripArt.photo(path)],
                    width: 104,
                    height: 104,
                    decode: 320,
                    fallback: const ColoredBox(
                      color: tripPaper,
                      child: SizedBox.square(dimension: 104, child: Icon(Icons.image_outlined, color: tripMuted)),
                    ),
                  ),
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: IconButton(
                      onPressed: () => onRemove(path),
                      tooltip: tr('Remove'),
                      visualDensity: VisualDensity.compact,
                      icon: const CircleAvatar(
                        radius: 12,
                        backgroundColor: Color(0x99000000),
                        child: Icon(Icons.close_rounded, size: 15, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Material(
          color: tripPaper,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onAdd,
            child: SizedBox(
              width: photos.isEmpty ? 156 : 104,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_photo_alternate_outlined, color: tripInk, size: 26),
                    const SizedBox(height: 6),
                    Flexible(
                      child: TripHeading(tr('Add photos'),
                          lines: 2,
                          width: photos.isEmpty ? 140 : 88,
                          align: TextAlign.center,
                          style: TripText.label.copyWith(color: tripInk, fontSize: 13.5)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
