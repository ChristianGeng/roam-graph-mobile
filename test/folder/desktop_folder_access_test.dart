import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roam_graph_mobile/folder/desktop_folder_access.dart';
import 'package:roam_graph_mobile/folder/org_files.dart';

Uint8List bytes(String text) => Uint8List.fromList(utf8.encode(text));
String hash(String text) => sha256.convert(utf8.encode(text)).toString();

void main() {
  late Directory dir;
  late DesktopFolderAccess access;
  final sep = Platform.pathSeparator;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('roam-desktop');
    Directory('${dir.path}${sep}roam${sep}sub').createSync(recursive: true);
    Directory('${dir.path}$sep.stversions').createSync();
    File('${dir.path}${sep}roam${sep}a.org').writeAsStringSync('A');
    File('${dir.path}${sep}roam${sep}sub${sep}b.org').writeAsStringSync('B');
    File('${dir.path}$sep.stversions${sep}old.org').writeAsStringSync('old');
    access = DesktopFolderAccess(
      statePath: '${dir.path}${sep}state.json',
      pick: () async => dir.path,
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('the folder is picked once and remembered (#116)', () async {
    expect(await access.savedFolder(), isNull);
    final picked = (await access.pickFolder())!;
    expect(picked.uri, dir.path);
    expect(picked.hasAccess, isTrue);
    expect(picked.canWrite, isTrue);
    final again = DesktopFolderAccess(statePath: '${dir.path}${sep}state.json');
    expect((await again.savedFolder())!.uri, dir.path);
  });

  group('further notes folders (#334)', () {
    late Directory second;
    late String statePath;

    DesktopFolderAccess pickOf(String path) =>
        DesktopFolderAccess(statePath: statePath, pick: () async => path);

    setUp(() {
      second = Directory.systemTemp.createTempSync('roam-desktop-second');
      statePath = '${dir.path}${sep}state.json';
    });
    tearDown(() => second.deleteSync(recursive: true));

    test('a state file of the single folder migrates: no further folder',
        () async {
      // The file as the app wrote it before several folders.
      File(statePath).writeAsStringSync(jsonEncode({'path': dir.path}));
      final old = DesktopFolderAccess(statePath: statePath);
      expect((await old.savedFolder())!.uri, dir.path);
      expect(await old.savedMoreFolders(), isEmpty);
    });

    test('a folder is added, remembered in order, and removed', () async {
      await access.pickFolder();
      final added = (await pickOf(second.path).addFolder())!;
      expect(added.uri, second.path);
      expect(added.hasAccess, isTrue);
      final again = DesktopFolderAccess(statePath: statePath);
      expect((await again.savedFolder())!.uri, dir.path);
      expect([for (final f in await again.savedMoreFolders()) f.uri],
          [second.path]);
      // The same folder twice is the same notes twice.
      await pickOf(second.path).addFolder();
      await pickOf(dir.path).addFolder();
      expect(await again.savedMoreFolders(), hasLength(1));

      await again.removeFolder(second.path);
      expect(await again.savedMoreFolders(), isEmpty);
      expect((await again.savedFolder())!.uri, dir.path);
    });

    test('choosing the first folder again keeps the further ones',
        () async {
      await access.pickFolder();
      await pickOf(second.path).addFolder();
      final third = Directory.systemTemp.createTempSync('roam-desktop-third');
      addTearDown(() => third.deleteSync(recursive: true));
      await pickOf(third.path).pickFolder();
      final again = DesktopFolderAccess(statePath: statePath);
      expect((await again.savedFolder())!.uri, third.path);
      expect([for (final f in await again.savedMoreFolders()) f.uri],
          [second.path]);
      // A further folder chosen as the first is the first only.
      await pickOf(second.path).pickFolder();
      expect(await again.savedMoreFolders(), isEmpty);
    });

    test('a folder inside another of the graph, or containing one, is '
        'refused', () async {
      await access.pickFolder();
      await pickOf(second.path).addFolder();
      Matcher refused() => throwsA(isA<PlatformException>()
          .having((e) => e.code, 'code', 'overlaps'));
      // Inside the first folder, and inside a further one.
      await expectLater(
          pickOf('${dir.path}${sep}roam').addFolder(), refused());
      Directory('${second.path}${sep}inner').createSync();
      await expectLater(
          pickOf('${second.path}${sep}inner').addFolder(), refused());
      // Containing a further folder, also as the first folder.
      await expectLater(pickOf(second.parent.path).addFolder(), refused());
      await expectLater(pickOf(second.parent.path).pickFolder(), refused());
      final again = DesktopFolderAccess(statePath: statePath);
      expect((await again.savedFolder())!.uri, dir.path);
      expect([for (final f in await again.savedMoreFolders()) f.uri],
          [second.path]);
      expect(DesktopFolderAccess.overlaps('/a/b', '/a/bc'), isFalse);
      expect(DesktopFolderAccess.overlaps('/a/b/', '/a/b'), isTrue);
    });

    test('the same folder in another spelling is the same folder', () async {
      await access.pickFolder();
      await pickOf(second.path).addFolder();
      // A slash at the end: not "inside", and not a second entry.
      final again = (await pickOf('${second.path}$sep').addFolder())!;
      expect(again.uri, second.path);
      await pickOf('${dir.path}$sep').addFolder();
      final state = DesktopFolderAccess(statePath: statePath);
      expect([for (final f in await state.savedMoreFolders()) f.uri],
          [second.path]);
      // Chosen as the first folder, it leaves the further ones.
      await pickOf('${second.path}$sep').pickFolder();
      expect(await state.savedMoreFolders(), isEmpty);
      // Choosing a further folder again checks it is that folder.
      await pickOf(dir.path).addFolder();
      expect((await pickOf('${dir.path}$sep').regrantFolder(dir.path))!.uri,
          dir.path);
      await expectLater(
        pickOf(second.path).regrantFolder(dir.path),
        throwsA(isA<PlatformException>()
            .having((e) => e.code, 'code', 'other_folder')),
      );
    });

    test('two removes at once both stay removed', () async {
      await access.pickFolder();
      final third = Directory.systemTemp.createTempSync('roam-desktop-third');
      addTearDown(() => third.deleteSync(recursive: true));
      await pickOf(second.path).addFolder();
      await pickOf(third.path).addFolder();
      final again = DesktopFolderAccess(statePath: statePath);
      await Future.wait([
        again.removeFolder(second.path),
        again.removeFolder(third.path),
      ]);
      expect(await again.savedMoreFolders(), isEmpty);
      expect((await again.savedFolder())!.uri, dir.path);
    });
  });

  test('lists files with paths from the folder, without Syncthing\'s',
      () async {
    final folder = (await access.pickFolder())!;
    final files = await access.listFiles(folder);
    final paths = {for (final f in files) f.path: f.isDirectory};
    expect(paths, {
      'state.json': false,
      'roam': true,
      'roam/a.org': false,
      'roam/sub': true,
      'roam/sub/b.org': false,
    });
    final a = files.firstWhere((f) => f.path == 'roam/a.org');
    expect(a.size, 1);
    expect(a.modified, greaterThan(0));
    expect(await access.readFiles([a]), [bytes('A')]);
  });

  group('what is walked (#338)', () {
    void write(String relative, [String text = 'x']) {
      final file = File('${dir.path}$sep${relative.replaceAll('/', sep)}');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(text);
    }

    Future<Set<String>> paths(String folderPath) async {
      final folder = (await DesktopFolderAccess(
        statePath: '${dir.path}${sep}state.json',
        pick: () async => folderPath,
      ).pickFolder())!;
      return {for (final f in await access.listFiles(folder)) f.path};
    }

    test('a large hidden directory is listed without being entered', () async {
      for (var i = 0; i < 200; i++) {
        write('.git/objects/o$i.org');
        write('roam/.claude/worktree/n$i.org');
      }
      final listed = await paths(dir.path);
      expect(listed.where((p) => p.contains('.git')), isEmpty);
      expect(listed.where((p) => p.contains('.claude')), isEmpty);
      expect(listed, containsAll(['roam/a.org', 'roam/sub/b.org']));
      expect(listed.length, 5);
    });

    test('a hidden directory is skipped also without roam/', () async {
      final plain = Directory.systemTemp.createTempSync('roam-plain');
      addTearDown(() => plain.deleteSync(recursive: true));
      File('${plain.path}${sep}a.org').writeAsStringSync('A');
      Directory('${plain.path}${sep}notes').createSync();
      File('${plain.path}${sep}notes${sep}b.org').writeAsStringSync('B');
      Directory('${plain.path}$sep.hidden').createSync();
      File('${plain.path}$sep.hidden${sep}c.org').writeAsStringSync('C');
      expect(await paths(plain.path), {'a.org', 'notes', 'notes/b.org'});
    });

    test('with roam/ only roam/ is entered; the folder\'s files are listed',
        () async {
      write('journal/2000-01-01.org');
      write('other/deep/d.org');
      final listed = await paths(dir.path);
      expect(listed.where((p) => p.startsWith('journal')), isEmpty);
      expect(listed.where((p) => p.startsWith('other')), isEmpty);
      expect(listed, containsAll(['state.json', 'roam/a.org']));
    });

    test('a folder that is roam/ itself is walked whole', () async {
      expect(await paths('${dir.path}${sep}roam'),
          {'a.org', 'sub', 'sub/b.org'});
    });

    test('a change outside roam/ does not change the listing', () async {
      // Picked once: each pick writes state.json, which is listed too.
      final folder = (await access.pickFolder())!;
      final before = {
        for (final f in await access.listFiles(folder)) f.path: f.modified,
      };
      write('journal/new.org');
      write('.git/HEAD');
      write('other/e.org');
      final after = {
        for (final f in await access.listFiles(folder)) f.path: f.modified,
      };
      expect(after, before);
      // A change in roam/ is seen.
      write('roam/new.org');
      final changed = {
        for (final f in await access.listFiles(folder)) f.path: f.modified,
      };
      expect(changed.keys, contains('roam/new.org'));
    });

    test('hidden directories and other top-level ones are not entered',
        () async {
      // A directory that cannot be read makes the walk fail if it is
      // entered, so this fails if one is entered and filtered afterwards.
      write('.git/locked/x.org');
      write('roam/.claude/locked/y.org');
      write('journal/locked/z.org');
      final locked = [
        '.git${sep}locked',
        'roam$sep.claude${sep}locked',
        'journal${sep}locked',
      ].map((r) => '${dir.path}$sep$r').toList();
      for (final l in locked) {
        Process.runSync('chmod', ['000', l]);
      }
      addTearDown(() {
        for (final l in locked) {
          Process.runSync('chmod', ['755', l]);
        }
      });
      final listed = await paths(dir.path);
      expect(listed, containsAll(['roam/a.org', 'roam/sub/b.org']));
    }, skip: Platform.isWindows ? 'chmod' : null);

    test('a symbolic link inside roam/ to a folder elsewhere is followed',
        () async {
      // As in a graph whose private part is another repository, linked in
      // as roam/private.
      final elsewhere = Directory.systemTemp.createTempSync('roam-private');
      addTearDown(() => elsewhere.deleteSync(recursive: true));
      Directory('${elsewhere.path}${sep}general').createSync();
      File('${elsewhere.path}${sep}general${sep}g.org').writeAsStringSync('G');
      Directory('${elsewhere.path}$sep.git').createSync();
      File('${elsewhere.path}$sep.git${sep}HEAD').writeAsStringSync('x');
      Link('${dir.path}${sep}roam${sep}private').createSync(elsewhere.path);
      final listed = await paths(dir.path);
      expect(listed,
          containsAll(['roam/private', 'roam/private/general/g.org']));
      expect(listed.where((p) => p.contains('.git')), isEmpty);
    }, skip: Platform.isWindows ? 'links need extra rights on Windows' : null);

    test('a directory named Roam is not taken for roam/', () async {
      // On a disk that ignores case, Directory('roam').exists() also finds
      // Roam/; the listing's names decide, as roamPrefix does.
      final plain = Directory.systemTemp.createTempSync('roam-capital');
      addTearDown(() => plain.deleteSync(recursive: true));
      Directory('${plain.path}${sep}Roam${sep}sub')
          .createSync(recursive: true);
      File('${plain.path}${sep}Roam${sep}sub${sep}n.org')
          .writeAsStringSync('N');
      File('${plain.path}${sep}top.org').writeAsStringSync('T');
      expect(await paths(plain.path),
          containsAll(['top.org', 'Roam', 'Roam/sub', 'Roam/sub/n.org']));
    });

    test('isHiddenDirectory', () {
      expect(isHiddenDirectory('.git'), isTrue);
      expect(isHiddenDirectory('.stversions'), isTrue);
      expect(isHiddenDirectory('roam'), isFalse);
      expect(isHiddenDirectory('a.b'), isFalse);
    });
  });

  test('a new file never replaces one; folders are made', () async {
    final roam = '${dir.path}${sep}roam';
    final made = await access.createFile(roam, 'new.org', bytes('N'));
    expect(File(made).readAsStringSync(), 'N');
    await expectLater(access.createFile(roam, 'a.org', bytes('X')),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'exists')));
    expect(File('$roam${sep}a.org').readAsStringSync(), 'A');
    final img = await access.createDirectory(roam, 'img');
    expect(Directory(img).existsSync(), isTrue);
    expect(await access.createDirectory(roam, 'img'), img);
    await expectLater(access.createDirectory(roam, 'a.org'),
        throwsA(isA<PlatformException>()
            .having((e) => e.code, 'code', 'not_a_dir')));
    // No temporary file is left.
    expect(Directory(roam).listSync().map((e) => e.path),
        isNot(contains(contains('.syncthing.'))));
  });

  test('symbolic links are followed, a loop ends', () async {
    if (Platform.isWindows) return;
    final elsewhere = Directory.systemTemp.createTempSync('roam-linked');
    addTearDown(() => elsewhere.deleteSync(recursive: true));
    File('${elsewhere.path}${sep}c.org').writeAsStringSync('C');
    Link('${dir.path}${sep}roam${sep}linked').createSync(elsewhere.path);
    Link('${dir.path}${sep}roam${sep}sub${sep}loop')
        .createSync('${dir.path}${sep}roam');
    final folder = (await access.pickFolder())!;
    final paths = {for (final f in await access.listFiles(folder)) f.path};
    expect(paths, contains('roam/linked/c.org'));
    expect(paths.where((p) => p.contains('loop/')), isEmpty);
  });

  test('a note that is a link is saved where it points', () async {
    if (Platform.isWindows) return;
    final elsewhere = Directory.systemTemp.createTempSync('roam-target');
    addTearDown(() => elsewhere.deleteSync(recursive: true));
    final target = '${elsewhere.path}${sep}real.org';
    File(target).writeAsStringSync('R');
    final roam = '${dir.path}${sep}roam';
    final link = '$roam${sep}link.org';
    Link(link).createSync(target);
    await access.replaceFile(roam, 'link.org', link,
        expected: hash('R'), bytes: bytes('R2'));
    expect(File(target).readAsStringSync(), 'R2');
    expect(FileSystemEntity.isLinkSync(link), isTrue);
    expect(elsewhere.listSync(), hasLength(1));
  });

  test('the write check leaves a file of its name alone', () async {
    final folder = (await access.pickFolder())!;
    expect(folder.canWrite, isTrue);
    expect(Directory(dir.path).listSync().map((e) => e.path),
        isNot(contains(contains('write-test'))));
  });

  test('replace and delete only over the version read', () async {
    final roam = '${dir.path}${sep}roam';
    final a = '$roam${sep}a.org';
    await access.replaceFile(roam, 'a.org', a,
        expected: hash('A'), bytes: bytes('A2'));
    expect(File(a).readAsStringSync(), 'A2');
    await expectLater(
        access.replaceFile(roam, 'a.org', a,
            expected: hash('A'), bytes: bytes('A3')),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'changed')));
    expect(File(a).readAsStringSync(), 'A2');
    await expectLater(access.deleteFile(a, expected: hash('A')),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'changed')));
    await access.deleteFile(a, expected: hash('A2'));
    expect(File(a).existsSync(), isFalse);
    await expectLater(access.deleteFile(a, expected: hash('A2')),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'missing')));
  });
}
