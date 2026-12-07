import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show max, min;

import 'package:collection/collection.dart';
import 'package:sagapi_assets/download_studio.dart';
import 'package:sagapi_assets/downloader.dart';
import 'package:sagapi_assets/globals.dart';
import 'package:sagapi_assets/move_assets.dart';
import 'package:sagapi_assets/task.dart';

import 'package:sagapi_assets/extract_assets.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

ProcessResult runGit(List<String> args, {bool check = false}) {
  final result = Process.runSync('git', args);
  if (check && result.exitCode != 0) {
    throw ProcessException(
      'git',
      args,
      '${result.stdout}${result.stderr}'.trim(),
      result.exitCode,
    );
  }
  return result;
}

void main(List<String> arguments) async {
  final savedir = p.join(Directory.current.path, bundlesDir);
  final bool forceUpdate = arguments.contains('--force');
  final forcePrefixes =
      arguments
          .where((argument) => argument.startsWith('--force-prefix='))
          .expand(
            (argument) =>
                argument.substring('--force-prefix='.length).split(','),
          )
          .where((prefix) => prefix.isNotEmpty)
          .toList();
  final onlyPrefixes =
      arguments
          .where((argument) => argument.startsWith('--only-prefix='))
          .expand(
            (argument) =>
                argument.substring('--only-prefix='.length).split(','),
          )
          .where((prefix) => prefix.isNotEmpty)
          .toList();
  final bool chibiOnly = arguments.contains('--chibi-only');
  final bool dryRun = arguments.contains('--dry-run');

  if (dryRun) {
    print('dry-run enabled: no commit or push will be performed');
  }
  if (forcePrefixes.isNotEmpty) {
    print('forcing prefixes: ${forcePrefixes.join(', ')}');
  }
  if (onlyPrefixes.isNotEmpty) {
    print('only prefixes: ${onlyPrefixes.join(', ')}');
  }
  if (chibiOnly) {
    print('chibi-only extraction enabled');
  }

  final originalBranch =
      runGit(['rev-parse', '--abbrev-ref', 'HEAD']).stdout.trim();

  // checkout assets branch. The assets branch is generated, so force the
  // local ref to match the remote even when an older local branch exists.
  runGit([
    "fetch",
    "--depth=1",
    "origin",
    "+$branchName:$branchName",
  ], check: true);
  runGit(["checkout", branchName], check: true);

  final config = jsonDecode(
    jsonDecode((await http.get(Uri.parse(cnNetworkConfigUrl))).body)['content'],
  );
  final networkUrls = config['configs'][config['funcVer']]['network'] as Map;
  final versionUrl = (networkUrls['hv'] as String).replaceAll(
    RegExp(r'\{0\}'),
    'Android',
  );
  final resVersion =
      jsonDecode((await http.get(Uri.parse(versionUrl))).body)['resVersion'];
  final assetsUrl = "${networkUrls['hu']}/Android/assets/$resVersion";

  final newDataList = await http.get(
    Uri.parse("$assetsUrl/hot_update_list.json"),
  );
  final newHotUpdateList = jsonDecode(newDataList.body);

  Map<String, dynamic>? oldHotUpdateListByNames;
  if (File(p.join(savedir, 'hot_update_list.json')).existsSync() &&
      !forceUpdate) {
    final oldHotUpdateListRaw =
        await File(p.join(savedir, 'hot_update_list.json')).readAsString();
    final oldHotUpdateList = jsonDecode(oldHotUpdateListRaw);

    oldHotUpdateListByNames = {};
    for (Map obj in (oldHotUpdateList['abInfos'] as List)) {
      oldHotUpdateListByNames[obj['name'] as String] = obj;
    }
  }

  List<Task> totalTasks = [];

  for (Map obj in (newHotUpdateList['abInfos'] as List)) {
    final name = obj['name'] as String;

    // all except audio and filter by desired bundles
    if (name.contains('audio') ||
        !spriteBundlePaths.any((path) => name.contains(path.join('/')))) {
      continue;
    }

    if (onlyPrefixes.isNotEmpty && !onlyPrefixes.any(name.contains)) {
      continue;
    }

    final forced = forcePrefixes.any(name.contains);
    if (!forced && oldHotUpdateListByNames != null) {
      final old = oldHotUpdateListByNames[name];
      if (old != null && old['hash'] == obj['hash']) {
        continue;
      }
    }

    totalTasks.add(Task(name: name, assetsUrl: assetsUrl));
  }

  if (totalTasks.isEmpty) {
    print('is up to date!');
    return;
  }

  await Directory(savedir).create();
  await downloadAKstudio();

  int totalTasksLength = totalTasks.length;
  int processedTasks = 0;
  final int numOfIso = max(Platform.numberOfProcessors - 1, 1);
  final tmpFolder = Directory(p.join(Directory.current.path, tmpDir));
  final bundleFolder = Directory(p.join(Directory.current.path, bundlesDir));

  while (totalTasks.isNotEmpty) {
    print("\nStarting to process. $processedTasks/$totalTasksLength");

    // just to be sure
    await tmpFolder.create();
    await bundleFolder.create();

    List<List<Task>> chunks =
        totalTasks.slices((totalTasks.length ~/ numOfIso) + 1).toList();
    List<Future<List<Task>>> isolatesTasks = List.generate(
      min(numOfIso, chunks.length),
      (i) => Isolate.run(
        () => processInDifferentIsolate(i, chunks[i], chibiOnly: chibiOnly),
      ),
    );
    // this will supposedly exit when over or max space reached
    List<List<Task>> remainingTasks = await Future.wait<List<Task>>(
      isolatesTasks,
    );

    totalTasks = [];
    for (List<Task> l in remainingTasks) {
      totalTasks += l;
    }
    processedTasks = totalTasksLength - totalTasks.length;

    print('moving files');
    moveAssets();

    // cleaning up just to be sure
    print('cleaning');
    await tmpFolder.delete(recursive: true);
    await bundleFolder.delete(recursive: true);

    if (dryRun) {
      print('[dry-run] chunk processed; changes kept in the working tree');
      continue;
    }

    // push current assets to repo
    print('pushing to git');
    await stdout.flush();
    Process.runSync('git', ['add', assetsDir]);
    // not sure what this does
    var result = Process.runSync('git', [
      'diff',
      '--cached',
      '--name-only',
      'assets',
    ]);
    print(result.stdout);
    // if ((result.stdout as String).trim().isEmpty) {
    //   continue;
    // }
    Process.runSync('git', [
      'commit',
      '-m',
      'update $resVersion $processedTasks/$totalTasksLength',
    ]);
    runGit(['log', '--oneline']);
    runGit(['push', 'origin', branchName], check: true);

    // clean git commit
    print('cleaning up git');
    var sha = runGit(['rev-parse', 'HEAD'], check: true).stdout.trim();
    runGit(['checkout', '--detach', sha], check: true);
    runGit([
      'fetch',
      '--depth=1',
      'origin',
      '+$branchName:$branchName',
    ], check: true);
    runGit(['checkout', branchName], check: true);
    runGit(['reflog', 'expire', '--expire=now', '--all']);
    runGit(['gc', '--prune=now']);
  }

  if (dryRun) {
    final status =
        runGit([
              'status',
              '--porcelain',
              '--untracked-files=all',
              '--',
              assetsDir,
            ]).stdout
            as String;
    var added = 0;
    var modified = 0;
    var deleted = 0;
    for (final line in status.split('\n')) {
      if (line.trim().isEmpty) {
        continue;
      }
      final code = line.length >= 2 ? line.substring(0, 2) : '';
      if (code == '??') {
        added++;
      } else if (code.contains('D')) {
        deleted++;
      } else {
        modified++;
      }
    }
    print(
      '[dry-run] assets changes: $added added, $modified modified, '
      '$deleted deleted',
    );
    print(
      '[dry-run] completed ${newHotUpdateList['versionId']}: '
      'no commit or push performed',
    );
    return;
  }

  await bundleFolder.create();
  await File(
    p.join(bundleFolder.path, 'hot_update_list.json'),
  ).writeAsBytes(newDataList.bodyBytes);

  // push final commit
  runGit(['add', bundlesDir]);
  runGit(['commit', '-m', 'update $resVersion final hot_update_list']);
  runGit(['push', 'origin', branchName], check: true);

  // CI checks out a single ref (often detached) and may not have a local
  // `master` branch. Return to the branch we started from when possible.
  if (originalBranch != 'HEAD' && originalBranch.isNotEmpty) {
    final result = runGit(['checkout', originalBranch]);
    if (result.exitCode != 0) {
      stderr.writeln('Could not return to $originalBranch: ${result.stderr}');
    }
  }
  print("updated ${newHotUpdateList['versionId']}");
}

Future<List<Task>> processInDifferentIsolate(
  int isoId,
  List<Task> taskList, {
  bool chibiOnly = false,
}) async {
  var queue = QueueList.from(taskList);
  int count = 0;
  final int length = taskList.length;
  final thisIsoClient = http.Client();
  final thisIsoBundleFolder = Directory(
    p.join(Directory.current.path, bundlesDir, isoId.toString()),
  );

  await thisIsoBundleFolder.create(recursive: true);

  while (queue.isNotEmpty) {
    Task t = queue.removeFirst()..isolateId = isoId;

    await Downloader.downloadSingleBundle(
      path: t.name,
      saveDirectory: thisIsoBundleFolder.path,
      assetsUrl: t.assetsUrl,
      isolateId: t.isolateId,
      isolateClient: thisIsoClient,
    );

    await extractAssetsAndDeleteBundle(
      bundlesPath: thisIsoBundleFolder.path,
      isoId: isoId,
      chibiOnly: chibiOnly,
    );

    count += 1;
    print("[I$isoId] $count/$length");

    // this step could introduce some inaccuracy cuz there will be probably some other isolates
    // working on the background
    // so im gonna increase the 'spare' space to cover that (hopefully)
    int folderSize = 0;
    Directory(p.join(Directory.current.path, tmpDir))
        .listSync(recursive: true)
        .whereType<File>()
        .forEach((e) => folderSize += e.lengthSync());

    if (folderSize > 1800 * 1024 * 1024) {
      break;
    }
  }

  thisIsoClient.close();

  return queue.toList();
}
