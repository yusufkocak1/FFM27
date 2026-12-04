import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'save_backend.dart';

SaveBackend createBackend() => _FileBackend();

class _FileBackend implements SaveBackend {
  Directory? _dir;

  Future<Directory> _directory() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationSupportDirectory();
    return _dir = await Directory('${base.path}/saves').create(recursive: true);
  }

  Future<File> _file(String name) async => File('${(await _directory()).path}/$name');

  @override
  Future<Uint8List?> read(String name) async {
    final file = await _file(name);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    final file = await _file(name);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<void> delete(String name) async {
    final file = await _file(name);
    if (await file.exists()) await file.delete();
  }
}
