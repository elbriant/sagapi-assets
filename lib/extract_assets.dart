import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sagapi_assets/globals.dart';

class ExtractTask {
  final String path;
  final String types;
  final String filtersByName;
  final String filtersByContainer;
  final String outputDir;
  final String groupMode;

  ExtractTask({
    required this.path,
    required this.types,
    required this.outputDir,
    this.filtersByName = '',
    this.filtersByContainer = '',
    this.groupMode = '',
  });

  Future<void> job() async {
    final args = <String>[
      p.join(
        Directory.current.path,
        "ArknightsStudioCLI",
        "ArknightsStudioCLI.dll",
      ),
      path,
      "-t",
      types,
      "-o",
      outputDir,
      "-g",
      groupMode.isNotEmpty ? groupMode : 'container',
      if (filtersByName.isNotEmpty) ...["--filter-by-name", filtersByName],
      if (filtersByContainer.isNotEmpty) ...[
        "--filter-by-container",
        filtersByContainer,
      ],
    ];

    final result = await Process.run("dotnet", args);

    if (result.exitCode != 0) {
      throw ProcessException(
        "dotnet",
        args,
        "${result.stdout}\n${result.stderr}".trim(),
        result.exitCode,
      );
    }
  }
}

Future<void> extractAssetsAndDeleteBundle({
  String? ouputPath,
  required String bundlesPath,
  int? isoId,
  bool chibiOnly = false,
}) async {
  final outputDir = ouputPath ?? p.join(Directory.current.path, tmpDir);

  await Directory(outputDir).create();

  final files =
      (await Directory(bundlesPath).list(recursive: true).toList())
          .whereType<File>()
          .where((element) {
            return element.path.endsWith('.ab') &&
                !element.path.endsWith('hot_update_list.json');
          })
          .toList();

  final bundleTasks = <String, List<ExtractTask>>{};

  void addTask(
    String filepath, {
    required List<String> types,
    String filtersByName = '',
    String filtersByContainer = '',
    String groupMode = '',
  }) {
    bundleTasks
        .putIfAbsent(filepath, () => [])
        .add(
          ExtractTask(
            path: filepath,
            types: types.join(','),
            outputDir: outputDir,
            filtersByName: filtersByName,
            filtersByContainer: filtersByContainer,
            groupMode: groupMode,
          ),
        );
  }

  for (var file in files) {
    final filepath = file.path;

    if (filepath.contains('charportraits')) {
      // legacy portrait hub, no longer contains portrait textures
      addTask(filepath, types: ["akPortrait", "textAsset"]);
    } else if (filepath.contains('char_portrait')) {
      // portraits live in spritepack/char_portrait_*.ab since ~2025-10-21
      addTask(filepath, types: ['sprite']);
    } else if (filepath.contains('chararts') || filepath.contains('skinpack')) {
      // Character art sprites keep the current flat `Sprite` output. When
      // only the chibis are being imported, skip this expensive pass.
      if (!chibiOnly) {
        addTask(filepath, types: ['sprite'], groupMode: 'type');
      }
      // Chibi Spine skeletons/atlases and their textures live in the same
      // bundle under the battle and building containers. Extract them in a
      // second pass so the existing character art output is unchanged.
      addTask(
        filepath,
        types: ['textAsset', 'tex2d'],
        filtersByContainer: 'dyn/battle,dyn/building',
      );
    } else if (filepath.contains(p.join('avg', 'effects'))) {
      // AVG effects are plain textures, not sprites.
      addTask(filepath, types: ['tex2d']);
    } else if (filepath.contains(p.join('avg', 'characters')) ||
        filepath.contains(p.join('avg', 'backgrounds')) ||
        filepath.contains(p.join('avg', 'bg')) ||
        filepath.contains(p.join('avg', 'images')) ||
        filepath.contains(p.join('avg', 'imgs')) ||
        filepath.contains(p.join('avg', 'items'))) {
      addTask(filepath, types: ['sprite']);
    } else if (filepath.contains(p.join('arts', 'dynchars'))) {
      addTask(
        filepath,
        types: ['tex2d', 'textAsset'],
        filtersByName: 'dyn_illust_',
      );
    } else if (filepath.contains(p.join('arts', 'dynavatars'))) {
      addTask(filepath, types: ['tex2d', 'textAsset']);
    } else {
      addTask(filepath, types: ['tex2d', 'textAsset']);
    }
  }

  for (final entry in bundleTasks.entries) {
    var succeeded = true;

    for (final task in entry.value) {
      try {
        await task.job();
      } on ProcessException catch (e) {
        succeeded = false;
        // Keep the bundle and make the failure loud instead of silently
        // dropping it. A second task (for example chibi extraction) must not
        // delete the bundle when the first one failed.
        stderr.writeln("[AKStudio I${isoId ?? '!'}] FAILED ${task.path}");
        stderr.writeln(
          "[AKStudio I${isoId ?? '!'}] exit=${e.errorCode} ${e.message}",
        );
        break;
      }
    }

    if (succeeded) {
      await File(entry.key).delete();
      print("[AKStudio I${isoId ?? '!'}] ${entry.key}");
    } else {
      stderr.writeln("[AKStudio I${isoId ?? '!'}] KEEPING ${entry.key}");
    }
  }
}
