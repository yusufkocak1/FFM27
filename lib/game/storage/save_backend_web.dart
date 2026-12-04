import 'dart:convert';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'save_backend.dart';

SaveBackend createBackend() => _LocalStorageBackend();

class _LocalStorageBackend implements SaveBackend {
  static const _prefix = 'ffm27.';

  @override
  Future<Uint8List?> read(String name) async {
    final text = web.window.localStorage.getItem('$_prefix$name');
    return text == null ? null : base64Decode(text);
  }

  @override
  Future<void> write(String name, Uint8List bytes) async =>
      web.window.localStorage.setItem('$_prefix$name', base64Encode(bytes));

  @override
  Future<void> delete(String name) async => web.window.localStorage.removeItem('$_prefix$name');
}
