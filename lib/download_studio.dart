import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as path;
import 'package:http/http.dart' as http;

Future<void> downloadAKstudio({bool forceUpdate = false}) async {
  final akstudioDir = path.join(Directory.current.path, 'ArknightsStudioCLI');

  if (!Directory(akstudioDir).existsSync() || forceUpdate) {
    if (forceUpdate && Directory(akstudioDir).existsSync()) {
      Directory(akstudioDir).deleteSync(recursive: true);
    }

    dynamic data;
    try {
      final token = Platform.environment['GITHUB_TOKEN'];
      final response = await http.get(
        Uri.parse(r'https://api.github.com/repos/aelurum/AssetStudio/releases'),
        headers: {
          'Accept': 'application/vnd.github+json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      );
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw HttpException(
          'Unexpected GitHub API response (${response.statusCode}): ${response.body}',
        );
      }
      data = decoded.firstWhere(
        (e) => (e['tag_name'] as String).startsWith('ak'),
      );
    } on Exception catch (e) {
      print('Network error downloading ak-studio: $e');
      rethrow;
    }

    final url =
        (data['assets'] as List).firstWhere(
          (element) =>
              (element['name'] as String).contains(
                RegExp(r'net6', caseSensitive: false),
              ) &&
              (element['name'] as String).contains(
                RegExp(r'portable', caseSensitive: false),
              ),
        )['browser_download_url'];

    final responseDownload = await http.get(Uri.parse(url));

    Directory(akstudioDir).createSync();

    final archive = ZipDecoder().decodeBytes(responseDownload.bodyBytes);
    for (final entry in archive) {
      if (entry.isFile) {
        final fileBytes = entry.readBytes()!;
        File(path.join(akstudioDir, entry.name))
          ..createSync(recursive: true)
          ..writeAsBytesSync(fileBytes);
      }
    }
  }

  if (Platform.isLinux) {
    await Process.run("chmod", ["+x", akstudioDir]);
  }
}
