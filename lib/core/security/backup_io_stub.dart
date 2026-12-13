// Browser placeholder. Backup file operations are intentionally disabled on web.
class File extends FileSystemEntity {
  File(this.path);
  final String path;
  Future<void> writeAsString(String value) async =>
      throw UnsupportedError('Backup file belum didukung pada web.');
  Future<String> readAsString() async =>
      throw UnsupportedError('Restore file belum didukung pada web.');
}

class Directory {
  Directory(this.path);
  final String path;
  Future<bool> exists() async => false;
  Future<Directory> create({bool recursive = false}) async => this;
  List<FileSystemEntity> listSync() => const [];
}

abstract class FileSystemEntity {}
