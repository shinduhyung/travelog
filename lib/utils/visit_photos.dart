import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:jidoapp/services/photo_backup.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 방문 기록 사진 보관. image_picker가 주는 파일은 임시 폴더에 있어 OS가 지울 수
/// 있으므로, 앱 문서 폴더로 복사해 둔다.
const _folder = 'visit_photos';
String? _documents;

/// 앱 시작 때 한 번 (저장된 사진을 화면에서 바로 찾기 위해).
Future<void> initVisitPhotos() async {
  try {
    _documents ??= (await getApplicationDocumentsDirectory()).path;
  } catch (_) {}
}

/// 고른 사진을 영구 폴더로 복사한다. 복사에 실패하면 원본을 그대로 쓴다.
Future<XFile?> keepPhoto(XFile? picked) async {
  if (picked == null) return null;
  try {
    await initVisitPhotos();
    final dir = Directory(p.join(_documents!, _folder));
    await dir.create(recursive: true);
    final name = '${DateTime.now().microsecondsSinceEpoch}${p.extension(picked.path)}';
    final kept = await File(picked.path).copy(p.join(dir.path, name));
    PhotoBackup.instance.keep(kept);
    return XFile(kept.path);
  } catch (_) {
    return picked;
  }
}

/// 저장된 경로의 파일. iOS는 업데이트 때 앱 폴더 경로가 바뀌므로, 없으면 지금의
/// 문서 폴더에서 같은 이름을 찾는다. 다른 폰에서 넣은 사진이면 계정에서 받아 온다.
File photoFile(String path) {
  final file = File(path);
  final documents = _documents;
  if (documents == null) return file;
  final own = p.basename(p.dirname(path.replaceAll(r'\', '/'))) == _folder;
  if (file.existsSync()) {
    if (own) PhotoBackup.instance.keep(file);
    return file;
  }
  final here = File(p.join(documents, _folder, p.basename(path)));
  if (own) here.existsSync() ? PhotoBackup.instance.keep(here) : PhotoBackup.instance.bring(here);
  return here;
}

/// 기록에 나오는 사진 가운데 이 폰에 있는 것을 모두 계정에 보관한다.
void backUpPhotos(Object? records) {
  final documents = _documents;
  if (documents == null) return;
  for (final name in PhotoBackup.namesIn(records)) {
    final file = File(p.join(documents, _folder, name));
    if (file.existsSync()) PhotoBackup.instance.keep(file);
  }
}

/// 사진을 이 폰과 계정에서 지운다.
Future<void> deletePhoto(String path) async {
  final file = photoFile(path);
  await PhotoBackup.instance.remove(p.basename(file.path));
  if (await file.exists()) await file.delete();
}
