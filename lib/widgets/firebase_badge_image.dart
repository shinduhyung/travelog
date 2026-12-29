import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

class _BadgeImageCacheManager {
  static const key = 'badgeImageDiskCache';

  static final CacheManager instance = CacheManager(
    Config(
      key,
      stalePeriod: const Duration(days: 180),
      maxNrOfCacheObjects: 700,
    ),
  );
}

class _BadgeImageUrlCache {
  static final Map<String, String> _resolved = {};
  static final Map<String, Future<String>> _inFlight = {};
  static final Set<String> _notFound = {};

  static Future<String> getUrl(String storagePath) {
    final cached = _resolved[storagePath];
    if (cached != null) return Future.value(cached);
    if (_notFound.contains(storagePath)) {
      return Future.error(StateError('Badge image not found on remote: $storagePath'));
    }

    final inFlight = _inFlight[storagePath];
    if (inFlight != null) return inFlight;

    final future = FirebaseStorage.instance
        .ref(storagePath)
        .getDownloadURL()
        .then((url) {
      _resolved[storagePath] = url;
      _inFlight.remove(storagePath);
      return url;
    }).catchError((Object e, StackTrace st) {
      if (e is FirebaseException && e.code == 'object-not-found') {
        _notFound.add(storagePath);
      }
      if (kDebugMode) {
        debugPrint('[FirebaseBadgeImage] getDownloadURL failed for "$storagePath": $e');
      }
      _inFlight.remove(storagePath);
      throw e;
    });

    _inFlight[storagePath] = future;
    return future;
  }
}

class FirebaseBadgeImage extends StatelessWidget {
  final String imagePath;
  final BoxFit fit;
  final double? width;
  final double? height;

  const FirebaseBadgeImage({
    Key? key,
    required this.imagePath,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  }) : super(key: key);

  /// `assets/badges/` and `assets/badge_levels/` are bundled locally in pubspec.yaml.
  static bool _isBundledLocally(String path) =>
      path.startsWith('assets/badges/') || path.startsWith('assets/badge_levels/');

  String get _storagePath => _storagePathOf(imagePath);

  static String _storagePathOf(String imagePath) {
    final rel =
        imagePath.startsWith('assets/') ? imagePath.substring(7) : imagePath;
    return 'badge_images/$rel';
  }

  /// The picture as a file, for drawing it outside the screen; null if it
  /// is bundled locally (so callers use AssetImage) or cannot be fetched.
  static Future<File?> fileOf(String imagePath) async {
    if (_isBundledLocally(imagePath)) return null;
    try {
      final url = await _BadgeImageUrlCache.getUrl(_storagePathOf(imagePath));
      return await _BadgeImageCacheManager.instance.getSingleFile(url);
    } catch (_) {
      return null;
    }
  }

  Widget _loadingPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: Colors.grey[100],
      child: const Center(
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.grey,
          ),
        ),
      ),
    );
  }

  Widget _missingBox() => Container(
        width: width,
        height: height,
        color: Colors.red[50],
        child: const Center(
          child: Icon(
            Icons.cloud_off_rounded,
            color: Colors.redAccent,
            size: 22,
          ),
        ),
      );

  Widget _errorFallback() {
    return Image.asset(
      imagePath,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (context, error, stackTrace) => _missingBox(),
    );
  }

  Widget _remoteImage() {
    return FutureBuilder<String>(
      future: _BadgeImageUrlCache.getUrl(_storagePath),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _loadingPlaceholder();
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return _isBundledLocally(imagePath) ? _missingBox() : _errorFallback();
        }
        final url = snapshot.data!;
        final uri = Uri.tryParse(url);
        if (url.isEmpty || uri == null || !uri.hasScheme || uri.host.isEmpty) {
          return _isBundledLocally(imagePath) ? _missingBox() : _errorFallback();
        }
        return CachedNetworkImage(
          imageUrl: url,
          cacheManager: _BadgeImageCacheManager.instance,
          fit: fit,
          width: width,
          height: height,
          fadeInDuration: const Duration(milliseconds: 150),
          placeholder: (context, url) => _loadingPlaceholder(),
          imageBuilder: (context, imageProvider) => Image(
            image: imageProvider,
            fit: fit,
            width: width,
            height: height,
          ),
          errorWidget: (context, url, error) =>
              _isBundledLocally(imagePath) ? _missingBox() : _errorFallback(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imagePath.isEmpty) return _missingBox();
    if (_isBundledLocally(imagePath)) {
      return Image.asset(
        imagePath,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (context, error, stackTrace) => _remoteImage(),
      );
    }
    return _remoteImage();
  }
}
