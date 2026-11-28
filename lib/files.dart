import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'shared.dart';

class Picked {
  final String name;
  final String? text; // text file content
  final String? image; // data URL
  Picked(this.name, {this.text, this.image});
}

class Files {
  static const _maxText = 60000;

  static Future<List<Picked>> pickFiles() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, withData: true);
    if (r == null) return [];
    final out = <Picked>[];
    for (final f in r.files) {
      final bytes = f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
      if (bytes == null) continue;
      final lower = f.name.toLowerCase();
      if (RegExp(r'\.(png|jpe?g|webp|gif)$').hasMatch(lower)) {
        out.add(Picked(f.name, image: _dataUrl(bytes, lower)));
      } else {
        var t = utf8.decode(bytes, allowMalformed: true);
        if (t.length > _maxText) t = '${t.substring(0, _maxText)}\n...[تم قص الملف]';
        out.add(Picked(f.name, text: t));
      }
    }
    return out;
  }

  static Future<List<Picked>> pickImages({bool camera = false}) async {
    final p = ImagePicker();
    if (camera) {
      final x = await p.pickImage(source: ImageSource.camera, maxWidth: 1280, imageQuality: 80);
      if (x == null) return [];
      return [Picked(x.name, image: _dataUrl(await x.readAsBytes(), x.name.toLowerCase()))];
    }
    final xs = await p.pickMultiImage(maxWidth: 1280, imageQuality: 80);
    final out = <Picked>[];
    for (final x in xs) {
      out.add(Picked(x.name, image: _dataUrl(await x.readAsBytes(), x.name.toLowerCase())));
    }
    return out;
  }

  static String _dataUrl(Uint8List b, String name) {
    final mime = name.endsWith('.png')
        ? 'image/png'
        : name.endsWith('.webp')
            ? 'image/webp'
            : name.endsWith('.gif')
                ? 'image/gif'
                : 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(b)}';
  }

  static String ext(String lang) {
    const m = {
      'python': 'py', 'py': 'py', 'dart': 'dart', 'javascript': 'js', 'js': 'js',
      'typescript': 'ts', 'ts': 'ts', 'html': 'html', 'css': 'css', 'json': 'json',
      'java': 'java', 'kotlin': 'kt', 'bash': 'sh', 'sh': 'sh', 'sql': 'sql',
      'yaml': 'yaml', 'xml': 'xml', 'cpp': 'cpp', 'c': 'c', 'go': 'go', 'rust': 'rs',
      'php': 'php', 'swift': 'swift', 'markdown': 'md',
    };
    return m[lang.toLowerCase()] ?? 'txt';
  }

  static Future<File> _write(String name, List<int> bytes) async {
    final d = await getTemporaryDirectory();
    final f = File('${d.path}/$name');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  /// Share one code block as a file through the Android share sheet.
  static Future<void> shareBlock(CodeBlock b, int i) async {
    final f = await _write('code_${i + 1}.${ext(b.lang)}', utf8.encode(b.code));
    await Share.shareXFiles([XFile(f.path)], text: 'NitroCode AI');
  }

  /// Zip all code blocks (plus project instructions) and share the zip.
  static Future<void> shareZip(List<CodeBlock> blocks, {String name = 'nitrocode_project', String? notes}) async {
    final ar = Archive();
    for (var i = 0; i < blocks.length; i++) {
      final data = utf8.encode(blocks[i].code);
      ar.addFile(ArchiveFile('code_${i + 1}.${ext(blocks[i].lang)}', data.length, data));
    }
    if (notes != null && notes.isNotEmpty) {
      final d = utf8.encode(notes);
      ar.addFile(ArchiveFile('README.md', d.length, d));
    }
    final bytes = ZipEncoder().encode(ar)!;
    final f = await _write('$name.zip', bytes);
    await Share.shareXFiles([XFile(f.path)], text: 'NitroCode AI');
  }

  static Future<void> shareText(String text) => Share.share(text);
}
