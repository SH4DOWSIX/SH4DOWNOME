import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/data/settings_editor.dart';
import 'package:sh4downome/data/settings_store.dart';
import 'package:sh4downome/data/updates.dart';

import '../support/fake_releases.dart';

void main() {
  group('a version', () {
    test('is read from tags as they are written on GitHub', () {
      expect(Version.ofTag('v4.0.1'), const Version(4, 0, 1));
      expect(Version.ofTag('3.0.4'), const Version(3, 0, 4));
      expect(Version.ofTag('v2.0.0Alpha'), const Version(2, 0, 0));
      expect(Version.ofTag('v5'), const Version(5, 0, 0));
      expect(Version.ofTag('v10.2'), const Version(10, 2, 0));
      expect(Version.ofTag('latest'), isNull);
      expect(Version.ofTag(''), isNull);
    });

    test('is newer by its first number that differs', () {
      const v = Version.new;
      expect(v(5, 0, 1).isNewerThan(v(5, 0, 0)), isTrue);
      expect(v(5, 1, 0).isNewerThan(v(5, 0, 9)), isTrue);
      expect(v(10, 0, 0).isNewerThan(v(9, 9, 9)), isTrue);
      expect(v(5, 0, 0).isNewerThan(v(5, 0, 0)), isFalse);
      expect(v(4, 0, 1).isNewerThan(v(5, 0, 0)), isFalse);
      expect(v(5, 0, 0).toString(), '5.0.0');
    });

    test("of this app is the one in pubspec.yaml", () {
      final line = File('pubspec.yaml')
          .readAsLinesSync()
          .singleWhere((line) => line.startsWith('version:'));
      expect(line, startsWith('version: $appVersion+'));
    });
  });

  group("GitHub's answer", () {
    String answer({Object? tag = 'v5.0.1', Object? page}) => jsonEncode({
      'tag_name': tag,
      'html_url':
          page ?? 'https://github.com/SH4DOWSIX/SH4DOWNOME/releases/tag/v5.0.1',
    });

    test('gives the version and its page', () {
      final release = GitHubReleases.readRelease(answer());
      expect(release.version, const Version(5, 0, 1));
      expect(
        release.page.toString(),
        'https://github.com/SH4DOWSIX/SH4DOWNOME/releases/tag/v5.0.1',
      );
    });

    test('only opens a page of these releases', () {
      for (final page in [
        'https://example.com/SH4DOWSIX/SH4DOWNOME/releases/tag/v5.0.1',
        'http://github.com/SH4DOWSIX/SH4DOWNOME/releases/tag/v5.0.1',
        'https://github.com/someone/else/releases/tag/v5.0.1',
        'file:///C:/Windows/System32/cmd.exe',
        42,
      ]) {
        expect(
          GitHubReleases.readRelease(answer(page: page)).page,
          GitHubReleases.allReleases,
          reason: '$page',
        );
      }
    });

    test('without a version is not a release', () {
      for (final text in [
        answer(tag: null),
        answer(tag: 'latest'),
        answer(tag: 5),
        '[]',
        '{"message": "Not Found"}',
      ]) {
        expect(
          () => GitHubReleases.readRelease(text),
          throwsFormatException,
          reason: text,
        );
      }
    });
  });

  group('checking', () {
    late FakeReleases releases;
    late List<Uri> opened;
    late ProviderContainer app;

    void open({Settings settings = const Settings()}) {
      app = ProviderContainer.test(
        overrides: [
          releasesProvider.overrideWithValue(releases),
          pageOpenerProvider.overrideWithValue((page) async {
            opened.add(page);
            return true;
          }),
          loadedSettingsProvider.overrideWithValue(LoadedSettings(settings)),
        ],
      );
    }

    setUp(() {
      releases = FakeReleases(const Version(6, 0, 0));
      opened = [];
      open();
    });

    UpdateCheck updates() => app.read(updatesProvider.notifier);
    UpdateState state() => app.read(updatesProvider);
    Version? announced() => app.read(announcedUpdateProvider);

    test('at start announces a newer version', () async {
      await updates().check(isAtStart: true);
      expect(state(), isA<UpdateAvailable>());
      expect(announced(), const Version(6, 0, 0));
    });

    test('from Settings finds it, without announcing it', () async {
      await updates().check();
      expect(state(), isA<UpdateAvailable>());
      expect(announced(), isNull);
    });

    test('finds nothing newer in this version or an older one', () async {
      for (final version in [appVersion, const Version(4, 0, 1)]) {
        releases.latestVersion = version;
        await updates().check(isAtStart: true);
        expect(state(), isA<UpToDate>(), reason: '$version');
        expect(announced(), isNull);
      }
    });

    test('says when there is no answer', () async {
      releases.isOffline = true;
      await updates().check(isAtStart: true);
      expect(state(), isA<CouldNotCheck>());
      expect(announced(), isNull);
    });

    test('shows that it is checking', () async {
      final checked = updates().check();
      expect(state(), isA<Checking>());
      await checked;
      expect(state(), isA<UpdateAvailable>());
    });

    test('Later stops announcing it until the next start', () async {
      await updates().check(isAtStart: true);
      updates().later();
      expect(announced(), isNull);
      expect(state(), isA<UpdateAvailable>());
      expect(app.read(settingsProvider).ignoredUpdate, isNull);
    });

    test('Open opens its page, and stops announcing it', () async {
      await updates().check(isAtStart: true);
      await updates().open();
      expect(opened, [releases.page]);
      expect(announced(), isNull);
    });

    test('an ignored version is not announced again at start', () async {
      await updates().check(isAtStart: true);
      updates().ignore();
      expect(announced(), isNull);
      final settings = app.read(settingsProvider);
      expect(settings.ignoredUpdate, '6.0.0');

      open(settings: settings);
      await updates().check(isAtStart: true);
      expect(announced(), isNull);
      expect(state(), isA<UpdateAvailable>());

      releases.latestVersion = const Version(6, 0, 1);
      await updates().check(isAtStart: true);
      expect(announced(), const Version(6, 0, 1));
    });
  });
}
