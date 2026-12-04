import 'dart:typed_data';

abstract interface class SaveBackend {
  Future<Uint8List?> read(String name);

  Future<void> write(String name, Uint8List bytes);

  Future<void> delete(String name);
}
