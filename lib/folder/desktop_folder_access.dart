/// [FolderAccess] on Linux, Windows and macOS (#116): the notes folder is
/// a plain folder on disk, read and written with `dart:io`, under the same
/// rules as on Android (`FolderAccess.kt`): new files appear only when
/// complete and never replace a file; a replace or delete happens only
/// over the version read, its SHA-256 checked just before (decision 10).
///
/// A "URI" here is the absolute path.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'folder_access.dart';
import 'org_files.dart';

class DesktopFolderAccess implements FolderAccess, MoreFolders {
  const DesktopFolderAccess({this.statePath, this.pick});

  /// The file that remembers the chosen folder; by default `folder.json`
  /// in the app's support folder.
  final String? statePath;

  /// The folder picker; tests replace it.
  final Future<String?> Function()? pick;

  Future<File> _state() async => File(statePath ??
      '${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}folder.json');

  static String _name(String path) {
    final parts = path.split(RegExp(r'[\\/]'))..removeWhere((p) => p.isEmpty);
    return parts.isEmpty ? path : parts.last;
  }

  static ChosenFolder _folder(String path) {
    final dir = Directory(path);
    final exists = dir.existsSync();
    return ChosenFolder(
      uri: path,
      name: _name(path),
      hasAccess: exists,
      canWrite: exists && _writable(path),
    );
  }

  /// Whether a file can be made in [path]: tried with a new, empty one,
  /// made only if no file has its name, and deleted only then.
  static bool _writable(String path) {
    final probe = File('$path${Platform.pathSeparator}'
        '.syncthing.roam-graph-write-test.$pid.${_unique()}.tmp');
    try {
      probe.createSync(exclusive: true);
    } on FileSystemException {
      return false;
    }
    try {
      probe.deleteSync();
    } on FileSystemException {
      // Made, so the folder is writable; an empty file is left.
    }
    return true;
  }

  static int _counter = 0;

  /// Unique within this process, for temporary names.
  static String _unique() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_counter++}';

  /// The saved state: the first folder (`path`, as it always was, so a
  /// state file from before several folders is read as it is) and the
  /// further ones (`more`, #334). Nothing saved gives no folder.
  Future<({String? path, List<String> more})> _saved() async {
    try {
      final file = await _state();
      if (!await file.exists()) return (path: null, more: <String>[]);
      final json = jsonDecode(await file.readAsString());
      if (json is! Map) return (path: null, more: <String>[]);
      final path = json['path'];
      final more = json['more'];
      return (
        path: path is String && path.isNotEmpty ? path : null,
        more: [
          if (more is List)
            for (final item in more)
              if (item is String && item.isNotEmpty) item,
        ],
      );
    } on Object {
      return (path: null, more: <String>[]);
    }
  }

  /// Writes the state: to a new file first, which then replaces the old
  /// one, so a write that stops half way leaves the old state.
  Future<void> _save(String? path, List<String> more) async {
    final file = await _state();
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.${_unique()}.tmp');
    await temp.writeAsString(
        jsonEncode({'path': ?path, if (more.isNotEmpty) 'more': more}),
        flush: true);
    await temp.rename(file.path);
  }

  /// The last change of the saved folders; each change waits for it.
  static Future<void> _lastChange = Future.value();

  /// Runs [change] (read the state, change it, write it) after every
  /// change started before it, so two quick changes, such as two removes,
  /// do not undo each other.
  static Future<T> _serially<T>(Future<T> Function() change) {
    final result = _lastChange.then((_) => change());
    _lastChange = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// [path] for comparing folders: slashes, no slash at the end, and on
  /// Windows in lower case.
  static String _comparable(String path) {
    var clean = Directory(path).absolute.path.replaceAll('\\', '/');
    while (clean.length > 1 && clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    return Platform.isWindows ? clean.toLowerCase() : clean;
  }

  /// Whether the folders [a] and [b] are the same or one is inside the
  /// other (#334).
  static bool overlaps(String a, String b) {
    final x = _comparable(a);
    final y = _comparable(b);
    bool inside(String inner, String outer) =>
        inner.startsWith(outer.endsWith('/') ? outer : '$outer/');
    return x == y || inside(x, y) || inside(y, x);
  }

  /// Whether [a] and [b] are the same folder, also when written another
  /// way (a slash at the end; on Windows another case).
  static bool sameFolder(String a, String b) =>
      _comparable(a) == _comparable(b);

  /// Refuses [path] if it is inside one of [others] or contains one
  /// (#334): the notes would be read twice. The same folder, in any
  /// spelling, is not refused. Symbolic links are not resolved.
  static void _refuseOverlap(String path, Iterable<String> others) {
    for (final other in others) {
      if (!sameFolder(other, path) && overlaps(path, other)) {
        throw PlatformException(
          code: 'overlaps',
          message: '${_name(path)} is inside ${_name(other)} or contains '
              'it. Choose folders that are not inside each other.',
        );
      }
    }
  }

  Future<String?> _pickPath() async {
    final path = await (pick ?? () => getDirectoryPath(
          confirmButtonText: 'Use this folder',
        ))();
    return path == null || path.isEmpty ? null : path;
  }

  @override
  Future<ChosenFolder?> savedFolder() async {
    final path = (await _saved()).path;
    return path == null ? null : _folder(path);
  }

  @override
  Future<ChosenFolder?> pickFolder() async {
    final path = await _pickPath();
    if (path == null) return null;
    // The further folders stay; a folder already among them is the first
    // now, not both. A folder inside one of them, or containing one, is
    // refused.
    return _serially(() async {
      final saved = await _saved();
      _refuseOverlap(path, saved.more);
      await _save(path, [
        for (final other in saved.more)
          if (!sameFolder(other, path)) other,
      ]);
      return _folder(path);
    });
  }

  @override
  Future<List<ChosenFolder>> savedMoreFolders() async =>
      [for (final path in (await _saved()).more) _folder(path)];

  @override
  Future<ChosenFolder?> addFolder() async {
    final path = await _pickPath();
    if (path == null) return null;
    return _serially(() async {
      final saved = await _saved();
      // The same folder twice, or one inside another, would be the same
      // notes twice.
      _refuseOverlap(path, [?saved.path, ...saved.more]);
      // Already in the graph, in any spelling: nothing changes.
      for (final known in [?saved.path, ...saved.more]) {
        if (sameFolder(known, path)) return _folder(known);
      }
      await _save(saved.path, [...saved.more, path]);
      return _folder(path);
    });
  }

  /// On the desktop the access is the file system's: choosing the folder
  /// again only checks it is the same one, and reads its access anew.
  @override
  Future<ChosenFolder?> regrantFolder(String uri) async {
    final path = await _pickPath();
    if (path == null) return null;
    if (!sameFolder(path, uri)) {
      throw PlatformException(
        code: 'other_folder',
        message: 'Choose ${_name(uri)} again to allow writing to it.',
      );
    }
    return _folder(uri);
  }

  @override
  Future<void> removeFolder(String uri) => _serially(() async {
        final saved = await _saved();
        await _save(saved.path, [
          for (final other in saved.more)
            if (other != uri) other,
        ]);
      });

  @override
  Future<List<FolderFile>> listFiles(ChosenFolder folder) async {
    final root = Directory(folder.uri);
    if (!await root.exists()) {
      throw PlatformException(
          code: 'missing', message: '${folder.uri} is not there.');
    }
    final files = <FolderFile>[];
    // Symbolic links are followed, as org-roam's file list does (`find
    // -L`); a folder already seen is not entered again, so a loop ends.
    final seen = <String>{await root.resolveSymbolicLinks()};
    // Only what the graph reads is entered (#338): `roam/` when the folder
    // has one (the folder's own files are listed, its other directories
    // are not entered), else the whole folder. Hidden directories never.
    // The decision uses the names in the listing, exactly as roamPrefix
    // does: Directory.exists would also find `Roam/` on a disk that ignores
    // case, and then every directory of the folder would be skipped.
    final top = await root.list(followLinks: true).toList();
    final onlyRoam = _name(folder.uri) != roamDirectory &&
        top.any((e) => e is Directory && _name(e.path) == roamDirectory);
    Future<void> walk(Directory dir, String prefix) async {
      final entities = prefix.isEmpty
          ? Stream.fromIterable(top)
          : dir.list(followLinks: true);
      await for (final entity in entities) {
        final name = _name(entity.path);
        final path = prefix.isEmpty ? name : '$prefix/$name';
        if (entity is Directory) {
          if (isHiddenDirectory(name)) continue;
          if (onlyRoam && prefix.isEmpty && name != roamDirectory) continue;
          String real;
          try {
            real = await entity.resolveSymbolicLinks();
          } on FileSystemException {
            continue;
          }
          if (!seen.add(real)) continue;
          files.add(FolderFile(path: path, uri: entity.path, isDirectory: true));
          await walk(entity, path);
        } else if (entity is File) {
          final stat = await entity.stat();
          files.add(FolderFile(
            path: path,
            uri: entity.path,
            modified: stat.modified.millisecondsSinceEpoch,
            size: stat.size,
          ));
        }
      }
    }

    await walk(root, '');
    return files;
  }

  @override
  Future<List<Uint8List?>> readFiles(List<FolderFile> files) async => [
        for (final file in files)
          await File(file.uri)
              .readAsBytes()
              .then<Uint8List?>((b) => b, onError: (Object _) => null),
      ];

  /// Android only: the desktop opens notes in Emacs instead.
  @override
  Future<bool> openElsewhere(FolderFile file) async => false;

  String _join(String dir, String name) =>
      '$dir${dir.endsWith(Platform.pathSeparator) ? '' : Platform.pathSeparator}$name';

  @override
  Future<String> createDirectory(String dir, String name) async {
    final path = _join(dir, name);
    if (await File(path).exists()) {
      throw PlatformException(
          code: 'not_a_dir', message: '$name is a file, not a folder');
    }
    try {
      await Directory(path).create();
    } on FileSystemException catch (e) {
      throw PlatformException(code: 'write_failed', message: e.message);
    }
    return path;
  }

  /// A new temporary file in [dir], named as Syncthing names its own
  /// (`.syncthing.NAME.….tmp`, not synced), unique, so two writes never
  /// share one.
  File _tempFile(String dir, String name) =>
      File(_join(dir, '.syncthing.$name.$pid.${_unique()}.tmp'));

  Future<File> _temp(String dir, String name, List<int> bytes) async {
    final temp = _tempFile(dir, name);
    await temp.create(exclusive: true);
    await temp.writeAsBytes(bytes, flush: true);
    return temp;
  }

  @override
  Future<String> createFile(String dir, String name, Uint8List bytes) async {
    final path = _join(dir, name);
    File? temp;
    var claimed = false;
    try {
      temp = await _temp(dir, name, bytes);
      // The name is claimed with an empty file that only this call can
      // make (`exclusive`): a file that is there, or one another program
      // makes meanwhile, is never replaced. Then the full file is renamed
      // over the empty one.
      try {
        await File(path).create(exclusive: true);
      } on FileSystemException {
        throw PlatformException(
            code: 'exists', message: '$name exists already');
      }
      claimed = true;
      await temp.rename(path);
      claimed = false;
      return path;
    } on FileSystemException catch (e) {
      throw PlatformException(code: 'write_failed', message: e.message);
    } finally {
      if (temp != null && await temp.exists()) await temp.delete();
      // A failed rename leaves the empty claim: it goes.
      if (claimed) {
        try {
          if (await File(path).length() == 0) await File(path).delete();
        } on FileSystemException {
          // Gone already.
        }
      }
    }
  }

  Future<void> _checkHash(String uri, String expected) async {
    final file = File(uri);
    if (!await file.exists()) {
      throw PlatformException(code: 'missing', message: '$uri is gone');
    }
    if (sha256.convert(await file.readAsBytes()).toString() != expected) {
      throw PlatformException(
          code: 'changed', message: '$uri changed since it was read');
    }
  }

  @override
  Future<String> replaceFile(
    String dir,
    String name,
    String uri, {
    required String expected,
    required Uint8List bytes,
  }) async {
    File? temp;
    File? old;
    // A note that is a symbolic link is saved where it points: the link
    // stays, and the temporary files are next to the real file, so each
    // rename stays on one file system.
    final String real;
    try {
      real = await File(uri).resolveSymbolicLinks();
    } on FileSystemException {
      throw PlatformException(code: 'missing', message: '$name is gone');
    }
    final realDir = File(real).parent.path;
    try {
      temp = await _temp(realDir, name, bytes);
      await _checkHash(real, expected);
      // As FolderAccess.kt: the old file is renamed aside first, and its
      // hash checked again there, where no editor writes. A save that
      // came between the first check and the rename is in it: then it is
      // put back, and nothing is replaced.
      old = _tempFile(realDir, '$name.old');
      await File(real).rename(old.path);
      if (sha256.convert(await old.readAsBytes()).toString() != expected) {
        await _putBack(old, real);
        old = null;
        throw PlatformException(
            code: 'changed', message: '$name changed since it was read');
      }
      if (await FileSystemEntity.type(real) != FileSystemEntityType.notFound) {
        // Written anew in the moment it was aside: that one stays.
        await old.delete();
        old = null;
        throw PlatformException(
            code: 'changed', message: '$name changed since it was read');
      }
      await temp.rename(real);
      await old.delete();
      old = null;
      return uri;
    } on FileSystemException catch (e) {
      if (old != null) await _putBack(old, real);
      old = null;
      throw PlatformException(code: 'write_failed', message: e.message);
    } finally {
      if (temp != null && await temp.exists()) await temp.delete();
    }
  }

  /// Renames [old] back to [uri], unless a file is there now.
  Future<void> _putBack(File old, String uri) async {
    if (await FileSystemEntity.type(uri) == FileSystemEntityType.notFound) {
      await old.rename(uri);
    }
  }

  @override
  Future<void> deleteFile(String uri, {required String expected}) async {
    await _checkHash(uri, expected);
    try {
      await File(uri).delete();
    } on FileSystemException catch (e) {
      throw PlatformException(code: 'write_failed', message: e.message);
    }
  }
}
