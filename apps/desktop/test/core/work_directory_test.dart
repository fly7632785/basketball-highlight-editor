import 'dart:io';

import 'package:desktop/core/project_session.dart';
import 'package:desktop/core/work_directory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String nativePath(String path) => path.replaceAll('/', Platform.pathSeparator);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory sandbox;
  late Directory program;
  late Map<String, String> environment;

  WorkDirectories directories({String? executable}) => WorkDirectories(
    environment: environment,
    executable: executable ?? '${program.path}/BHE.exe',
    isWindows: true,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final folder = await Directory.systemTemp.createTemp('bhe-storage-test-');
    sandbox = Directory(await folder.resolveSymbolicLinks());
    program = await Directory(
      '${sandbox.path}/D/Apps/BHE',
    ).create(recursive: true);
    for (final file in [
      'BHE.exe',
      'bhe-release.json',
      'flutter_windows.dll',
      'runtime/python/python.exe',
    ]) {
      final entry = File('${program.path}/$file');
      await entry.create(recursive: true);
    }
    environment = {
      'USERPROFILE': '${sandbox.path}/C/Profiles/qa',
      'LOCALAPPDATA': '${sandbox.path}/C/Profiles/qa/AppData/Local',
    };
  });

  tearDown(() => sandbox.delete(recursive: true));

  test(
    'release layout uses the running executable sibling across replacement',
    () async {
      final root = nativePath('${program.parent.path}/BHE 数据');
      final working = await directories().resolve();
      expect(working.root, root);
      expect(working.projects, nativePath('$root/Projects'));
      expect(working.temp, nativePath('$root/Temp'));
      expect(await Directory('${program.path}/Projects').exists(), isFalse);
      final data = await File(
        '${working.projects}/retained.txt',
      ).writeAsString('fixture');
      await program.rename('${program.path}.previous');
      await Directory(program.path).create();
      for (final file in [
        'BHE.exe',
        'bhe-release.json',
        'flutter_windows.dll',
        'runtime/python/python.exe',
      ]) {
        await File('${program.path}/$file').create(recursive: true);
      }
      expect((await directories().resolve()).root, root);
      expect(await data.readAsString(), 'fixture');
    },
  );

  test(
    'manual choice survives reload, unavailable selection blocks, restore uses auto',
    () async {
      final preference = directories();
      final custom = await Directory(
        '${sandbox.path}/E/比赛素材',
      ).create(recursive: true);
      await preference.choose(custom.path);
      await (await SharedPreferences.getInstance()).reload();
      final restarted = directories();
      expect(
        nativePath((await restarted.resolve()).projects),
        nativePath('${custom.path}/Projects'),
      );
      expect(
        nativePath((await restarted.exportTemp())!),
        nativePath('${custom.path}/Temp'),
      );
      expect(
        (await restarted.discoveryRoots()).trusted,
        contains(restarted.legacyProjects),
      );
      await custom.rename('${sandbox.path}/disconnected');
      await expectLater(
        restarted.resolve(),
        throwsA(isA<SessionStateException>()),
      );
      await expectLater(
        restarted.exportTemp(),
        throwsA(isA<SessionStateException>()),
      );
      expect(await Directory(custom.path).exists(), isFalse);
      expect(await Directory(restarted.legacyProjects).exists(), isFalse);
      expect(await restarted.selected, custom.path);
      await restarted.restoreAutomatic();
      expect(
        (await restarted.resolve()).root,
        nativePath('${program.parent.path}/BHE 数据'),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(recentProjectRootsPrefsKey), isFalse);
      final remembered = (await restarted.discoveryRoots()).trusted.map(nativePath);
      expect(remembered, contains(nativePath('${custom.path}/Projects')));
    },
  );

  test(
    'rejects project folders and descendants before changing the setting',
    () async {
      final work = directories();
      final safe = await Directory('${sandbox.path}/workspace').create();
      await work.choose(safe.path);
      final project = await Directory('${sandbox.path}/project').create();
      await File(
        '${project.path}/project.db',
      ).writeAsString('synthetic marker');
      final child = await Directory('${project.path}/child').create();
      for (final path in [project.path, child.path]) {
        await expectLater(
          work.choose(path),
          throwsA(isA<SessionStateException>()),
        );
        expect(await work.selected, safe.path);
        expect(await Directory('$path/Projects').exists(), isFalse);
        expect(await Directory('$path/Temp').exists(), isFalse);
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(workDirectoryPrefsKey, child.path);
      await expectLater(work.resolve(), throwsA(isA<SessionStateException>()));
      expect(await Directory('${child.path}/Projects').exists(), isFalse);
      if (!Platform.isWindows) {
        final alias = await Directory('${sandbox.path}/linked-work').create();
        await Link('${alias.path}/Projects').create(child.path);
        await expectLater(
          work.choose(alias.path),
          throwsA(isA<SessionStateException>()),
        );
        expect(await Directory('${alias.path}/Temp').exists(), isFalse);
      }
    },
  );

  test(
    'Windows portable separate export skips the automatic Temp probe',
    () async {
      final work = directories();
      final location = await work.resolve();
      await Directory(location.temp).rename('${location.temp}-unavailable');
      final blocked = await File(location.temp).writeAsString('existing file');
      expect(await work.exportTemp(usesTemp: false), isNull);
      expect(await blocked.readAsString(), 'existing file');
    },
  );

  test(
    'unwritable auto sibling and unpackaged executable use existing defaults',
    () async {
      final blocker = await File(
        '${program.parent.path}/BHE 数据',
      ).writeAsString('blocked');
      final automatic = directories();
      expect((await automatic.resolve()).projects, automatic.legacyProjects);
      expect(await blocker.readAsString(), 'blocked');
      final development = directories(executable: '${sandbox.path}/BHE.exe');
      expect(
        (await development.resolve()).projects,
        development.legacyProjects,
      );
    },
  );

  test(
    'explicit project override stays exact and isolated from discovery',
    () async {
      final custom = await Directory(
        '${sandbox.path}/E/manual',
      ).create(recursive: true);
      await directories().choose(custom.path);
      final override = nativePath('${sandbox.path}/qa-projects');
      environment['BHE_PROJECTS_ROOT'] = override;
      final injected = directories();
      expect((await injected.resolve()).projects, override);
      expect(await injected.exportTemp(), nativePath('$override/Temp'));
      final roots = await injected.discoveryRoots();
      expect(roots.trusted, {override});
      expect(roots.legacy, isEmpty);
    },
  );

  test(
    'install, runtime and replacement staging cannot host work folders',
    () async {
      final preference = directories();
      final stage = await Directory(
        '${program.parent.path}/.bhe-update-0123456789abcdef0123456789abcdef/BHE',
      ).create(recursive: true);
      for (final forbidden in [
        program.path,
        '${program.path}/runtime',
        stage.path,
      ]) {
        await expectLater(
          preference.choose(forbidden),
          throwsA(isA<SessionStateException>()),
        );
        expect(await Directory('$forbidden/Temp').exists(), isFalse);
      }
      environment['LOCALAPPDATA'] = program.parent.path;
      await expectLater(
        preference.checkProjectDestination(preference.fallbackProjects),
        throwsA(isA<FileSystemException>()),
      );
      expect(await preference.selected, isNull);
    },
  );
}
