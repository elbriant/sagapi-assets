import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:sagapi_assets/globals.dart';

typedef FileNameTransform = String Function(String name);

class MoveData {
  final List<String> from;
  final List<String> to;
  final bool moveAsFolder;
  final FileNameTransform? transformName;

  const MoveData({
    required this.from,
    required this.to,
    this.moveAsFolder = false,
    this.transformName,
  });
}

void logMove(String path) {
  print('[move] moved $path');
}

/// AVG scripts address sprites with names like `char_220_grani#5` and
/// `avg_377_gdglow_1#1$1`. `#` is not URL friendly, so it is replaced with
/// `_`; `$` and every other character are preserved.
String normalizeAvgName(String name) => name.replaceAll('#', '_');

/// Official textures sometimes differ in case from the `iconId` in
/// `item_table.json`. GitHub raw URLs are case-sensitive, so publish the
/// casing the client requests.
const Map<String, String> itemIconNameOverrides = {
  'act42d0_token_evaluation.png': 'act42d0_token_Evaluation.png',
};

String normalizeItemIconName(String name) =>
    itemIconNameOverrides[name] ?? name;

void _moveAndDelete(MoveData data) {
  Directory pathFrom = Directory(
    p.joinAll([Directory.current.path, tmpDir, ...data.from]),
  );
  if (pathFrom.existsSync()) {
    Directory pathTo = Directory(
      p.joinAll([Directory.current.path, assetsDir, ...data.to]),
    )..createSync(recursive: true);

    for (File file in pathFrom.listSync(recursive: true).whereType<File>()) {
      final relativePath = p.relative(file.path, from: pathFrom.path);
      final relativeParts = p.split(relativePath);
      final transformedParts =
          data.transformName == null
              ? relativeParts
              : relativeParts.map(data.transformName!).toList();
      final targetRelative =
          data.moveAsFolder
              ? p.joinAll(transformedParts)
              : transformedParts.last;
      final targetPath = p.join(pathTo.path, targetRelative);

      File(targetPath).parent.createSync(recursive: true);
      final targetFile = File(targetPath);
      if (targetFile.existsSync()) {
        targetFile.deleteSync();
      }

      try {
        // Moving within the same repository volume is much faster than
        // copying every extracted PNG and deleting the original.
        file.renameSync(targetPath);
      } on FileSystemException {
        file.copySync(targetPath);
        file.deleteSync();
      }
      logMove(file.path);
    }
  }
}

const List<MoveData> movedatas = [
  MoveData(from: ['dyn', 'arts', 'building', 'skills'], to: ['building_skill']),
  MoveData(from: ['dyn', 'arts', 'camplogo'], to: ['logo']),
  MoveData(from: ['dyn', 'arts', 'charavatars'], to: ['charavatars']),
  MoveData(from: ['dyn', 'arts', 'charportraits'], to: ['charportraits']),
  MoveData(
    from: ['dyn', 'arts', 'dynchars'],
    to: ['dyn', 'dynchars'],
    moveAsFolder: true,
  ),
  MoveData(
    from: ['dyn', 'arts', 'dynavatars'],
    to: ['dyn', 'dynavatars'],
    moveAsFolder: true,
  ),
  MoveData(
    from: ['dyn', 'arts', 'dyncharstart'],
    to: ['dyn', 'dyncharstart'],
    moveAsFolder: true,
  ),
  MoveData(
    from: ['dyn', 'arts', 'dynportraits'],
    to: ['dyn', 'dynportraits'],
    moveAsFolder: true,
  ),
  MoveData(from: ['dyn', 'arts', 'enemies'], to: ['enemies']),
  MoveData(
    from: ['dyn', 'arts', 'items', 'icons'],
    to: ['items'],
    transformName: normalizeItemIconName,
  ),
  MoveData(
    from: ['dyn', 'activity', 'commonassets', '[uc]items'],
    to: ['items'],
    transformName: normalizeItemIconName,
  ),
  MoveData(
    from: ['dyn', 'arts', 'ui', 'rogueliketopic', 'itempic'],
    to: ['items', 'is'],
  ),
  MoveData(from: ['dyn', 'arts', 'skills'], to: ['skills']),
  MoveData(from: ['dyn', 'arts', 'ui'], to: ['ui'], moveAsFolder: true),
  MoveData(
    from: ['dyn', 'avg', 'characters'],
    to: ['avg', 'characters'],
    transformName: normalizeAvgName,
  ),
  MoveData(
    from: ['dyn', 'avg', 'backgrounds'],
    to: ['avg', 'backgrounds'],
    transformName: normalizeAvgName,
  ),
  MoveData(
    from: ['dyn', 'avg', 'images'],
    to: ['avg', 'images'],
    transformName: normalizeAvgName,
  ),
  MoveData(
    from: ['dyn', 'avg', 'items'],
    to: ['avg', 'items'],
    transformName: normalizeAvgName,
  ),
  MoveData(
    from: ['dyn', 'avg', 'effects'],
    to: ['avg', 'effects'],
    moveAsFolder: true,
    transformName: normalizeAvgName,
  ),
  MoveData(
    from: ['dyn', 'building', 'vault', 'characters'],
    to: ['chibis', 'base'],
  ),
  MoveData(
    from: ['dyn', 'battle', 'prefabs', 'skins', 'character'],
    to: ['chibis', 'battle'],
    moveAsFolder: true,
  ),
  MoveData(from: ['Sprite'], to: ['chararts']),
];

void moveAssets() {
  for (var data in movedatas) {
    _moveAndDelete(data);
  }
}
