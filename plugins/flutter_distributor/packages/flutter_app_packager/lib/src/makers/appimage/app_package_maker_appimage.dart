import 'dart:io';

import 'package:flutter_app_packager/src/api/app_package_maker.dart';
import 'package:flutter_app_packager/src/makers/appimage/make_appimage_config.dart';
import 'package:path/path.dart' as path;
import 'package:shell_executor/shell_executor.dart';

class AppPackageMakerAppImage extends AppPackageMaker {
  @override
  String get name => 'appimage';
  @override
  String get platform => 'linux';
  @override
  bool get isSupportedOnCurrentPlatform => Platform.isLinux;
  @override
  String get packageFormat => 'appimage';

  @override
  MakeConfigLoader get configLoader {
    return MakeAppImageConfigLoader()
      ..platform = platform
      ..packageFormat = packageFormat;
  }

  Future<Set<String>> _getSharedDependencies(String so) async {
    final value = await $('ldd', ['-d', so]);
    if (value.exitCode != 0) {
      throw MakeError(value.stderr ?? '');
    }
    final lines = value.stdout ?? '';
    final List<String> soDeps = lines
        .split('\n')
        .where(
          (line) => line.contains('=>') && line.trim().startsWith('lib'),
        )

        /// converts this:
        ///  libkeybinder-3.0.so.0 => /lib64/libkeybinder-3.0.so.0 (0x00007f6513811000)
        /// to this:
        ///  /lib64/libkeybinder-3.0.so.0
        .map<String>(
          (line) => line.split(' => ')[1].trim().split(' ').first.trim(),
        )
        .toList();
    soDeps.sort();
    return Set<String>.from(soDeps);
  }

  @override
  Future<MakeResult> make(MakeConfig config) {
    return _make(
      config.buildOutputDirectory,
      outputDirectory: config.outputDirectory,
      makeConfig: config as MakeAppImageConfig,
    );
  }

  Future<MakeResult> _make(
    Directory appDirectory, {
    required Directory outputDirectory,
    required MakeAppImageConfig makeConfig,
  }) async {
    try {
      await $('cp', [
        '-r',
        appDirectory.path,
        path.join(
          makeConfig.packagingDirectory.path,
          '${makeConfig.appName}.AppDir',
        ),
      ]).then((value) {
        if (value.exitCode != 0) {
          throw MakeError(value.stderr ?? '');
        }
      });

      final desktopFile = File(
        path.join(
          makeConfig.packagingDirectory.path,
          '${makeConfig.appName}.AppDir',
          '${makeConfig.appName}.desktop',
        ),
      )..createSync(recursive: true);

      await desktopFile.writeAsString(makeConfig.desktopFileContent);

      final appRunFile = File(
        path.join(
          makeConfig.packagingDirectory.path,
          '${makeConfig.appName}.AppDir',
          'AppRun',
        ),
      )..createSync(recursive: true);

      await appRunFile.writeAsString(makeConfig.appRunContent);

      await $('chmod', ['+x', appRunFile.path]).then((value) {
        if (value.exitCode != 0) {
          throw MakeError(value.stderr ?? '');
        }
      });

      final iconFile = File(makeConfig.icon);
      if (!iconFile.existsSync()) {
        throw MakeError("icon ${makeConfig.icon} path doesn't exist");
      }

      await iconFile.copy(
        path.join(
          makeConfig.packagingDirectory.path,
          '${makeConfig.appName}.AppDir',
          '${makeConfig.appName}${path.extension(makeConfig.icon)}',
        ),
      );

      final icon256x256 = path.join(
        makeConfig.packagingDirectory.path,
        '${makeConfig.appName}.AppDir/usr/share/icons/hicolor/256x256/apps',
      );
      final icon128x128 = path.join(
        makeConfig.packagingDirectory.path,
        '${makeConfig.appName}.AppDir/usr/share/icons/hicolor/128x128/apps',
      );

      await $('mkdir', [
        '-p',
        icon128x128,
        icon256x256,
      ]).then((value) {
        if (value.exitCode != 0) {
          throw MakeError(value.stderr ?? '');
        }
      });

      await iconFile.copy(
        path.join(
          icon128x128,
          '${makeConfig.appName}${path.extension(makeConfig.icon)}',
        ),
      );

      await iconFile.copy(
        path.join(
          icon256x256,
          '${makeConfig.appName}${path.extension(makeConfig.icon)}',
        ),
      );

      final defaultSharedObjects = [
        'libapp.so',
        'libflutter_linux_gtk.so',
        'libgtk-3.so.0',
      ];

      final appSOLibs = Directory(
        path.join(
          makeConfig.packagingDirectory.path,
          '${makeConfig.appName}.AppDir/lib',
        ),
      )
          .listSync()
          .where((e) => !defaultSharedObjects.contains(path.basename(e.path)));

      await $('mkdir', [
        '-p',
        path.join(
          makeConfig.packagingDirectory.path,
          '${makeConfig.appName}.AppDir/usr/lib',
        ),
      ]).then((value) {
        if (value.exitCode != 0) {
          throw MakeError(value.stderr ?? '');
        }
      });

      final Set<String> libFlutterGtkDeps = await _getSharedDependencies(
        path.join(
          makeConfig.packagingDirectory.path,
          '${makeConfig.appName}.AppDir/lib/libflutter_linux_gtk.so',
        ),
      );

      await Future.wait(
        appSOLibs.map((so) async {
          final deps = await _getSharedDependencies(so.path);
          final Set<String> referencedSharedLibs =
              deps.difference(libFlutterGtkDeps)
                ..removeWhere(
                  (lib) => lib.contains('libflutter_linux_gtk.so'),
                );

          if (referencedSharedLibs.isEmpty) return;

          await $(
            'cp',
            <String>[
              ...referencedSharedLibs,
              path.join(
                makeConfig.packagingDirectory.path,
                '${makeConfig.appName}.AppDir/usr/lib',
              ),
            ],
          ).then((value) {
            if (value.exitCode != 0) {
              throw MakeError(value.stderr ?? '');
            }
          });
        }),
      );

      await Future.wait(
        makeConfig.include.map((so) async {
          final file = await $('locate', <String>[so]).then((value) {
            if (value.exitCode != 0) {
              throw MakeError(value.stderr ?? '');
            }
            return value.stdout ?? '';
          }).then((out) {
            final paths = out
                .split('\n')
                .where((p) => p.isNotEmpty && !p.contains('/Trash'))
                .toList();
            if (paths.isEmpty) {
              throw MakeError("Can't find specified shared object $so");
            }
            return File(paths.first.trim());
          });

          await file.copy(
            path.join(
              makeConfig.packagingDirectory.path,
              '${makeConfig.appName}.AppDir/usr/lib/',
              path.basename(file.path),
            ),
          );
        }),
      );

      await $(
        'appimagetool',
        <String>[
          path.join(
            makeConfig.packagingDirectory.path,
            '${makeConfig.appName}.AppDir',
          ),
          makeConfig.outputFile.path.replaceAll('.appimage', '.AppImage'),
        ],
        environment: {
          'ARCH': 'x86_64',
        },
      ).then((value) {
        if (value.exitCode != 0) {
          throw MakeError(value.stderr ?? '');
        }
      });

      makeConfig.packagingDirectory.deleteSync(recursive: true);
      return MakeResult(makeConfig);
    } catch (e, stackTrace) {
      if (e is MakeError) rethrow;
      throw MakeError('${e.runtimeType}: $e\n$stackTrace');
    }
  }
}
