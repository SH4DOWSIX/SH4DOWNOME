import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'settings_editor.dart';

/// This app's version. The same as in `pubspec.yaml`, which a test checks.
const appVersion = Version(5, 0, 2);

/// A version as releases are numbered: major, minor and patch.
class Version implements Comparable<Version> {
  const Version(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  /// The version of a release's tag, such as `v4.0.1` or `3.0.4`. A missing minor or patch number
  /// counts as 0, and anything after the numbers, as in `v2.0.0Alpha`, is left out, as the Qt app
  /// does. Null if it does not start with a number.
  static Version? ofTag(String tag) {
    final match = RegExp(r'^v?(\d+)(?:\.(\d+))?(?:\.(\d+))?').firstMatch(tag);
    if (match == null) return null;
    int part(int group) => int.parse(match.group(group) ?? '0');
    return Version(part(1), part(2), part(3));
  }

  @override
  int compareTo(Version other) => major != other.major
      ? major.compareTo(other.major)
      : minor != other.minor
      ? minor.compareTo(other.minor)
      : patch.compareTo(other.patch);

  bool isNewerThan(Version other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) => other is Version && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// A published version, and the page to download it from.
class Release {
  const Release(this.version, this.page);

  final Version version;
  final Uri page;
}

/// Where releases are published.
abstract interface class Releases {
  /// The newest full release. Throws if it cannot be found out.
  Future<Release> latest();
}

/// The releases on GitHub, which the Qt app checks too. Pre-releases are left out.
class GitHubReleases implements Releases {
  const GitHubReleases();

  static final _latest = Uri.https(
    'api.github.com',
    '/repos/SH4DOWSIX/SH4DOWNOME/releases/latest',
  );

  /// Where every release is listed, for a release whose own page is not where it should be.
  static final allReleases = Uri.https(
    'github.com',
    '/SH4DOWSIX/SH4DOWNOME/releases',
  );

  static const _wait = Duration(seconds: 15);

  @override
  Future<Release> latest() async {
    final client = HttpClient()..connectionTimeout = _wait;
    try {
      final request = await client.getUrl(_latest);
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'SH4DOWNOME');
      final response = await request.close().timeout(_wait);
      final text = await response.transform(utf8.decoder).join().timeout(_wait);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('GitHub answered ${response.statusCode}');
      }
      return readRelease(text);
    } finally {
      client.close(force: true);
    }
  }

  /// The release that GitHub describes in [text]. Only a page of this app's own releases is
  /// opened, in case the answer is not what it should be.
  ///
  /// Throws a [FormatException] if it has no version.
  static Release readRelease(String text) {
    final json = jsonDecode(text);
    if (json is! Map<String, Object?>) {
      throw const FormatException('Not a release');
    }
    final tag = json['tag_name'];
    final version = tag is String ? Version.ofTag(tag) : null;
    if (version == null) {
      throw const FormatException('A release without a version');
    }
    final address = json['html_url'];
    final page = address is String ? Uri.tryParse(address) : null;
    final isOurs =
        page != null &&
        page.isScheme('https') &&
        page.host == allReleases.host &&
        page.path.startsWith('${allReleases.path}/');
    return Release(version, isOurs ? page : allReleases);
  }
}

/// What is known about a newer version.
sealed class UpdateState {
  const UpdateState();
}

class NotChecked extends UpdateState {
  const NotChecked();
}

class Checking extends UpdateState {
  const Checking();
}

class UpToDate extends UpdateState {
  const UpToDate();
}

class CouldNotCheck extends UpdateState {
  const CouldNotCheck();
}

class UpdateAvailable extends UpdateState {
  const UpdateAvailable(this.release, {required this.isAnnounced});

  final Release release;

  /// Whether the main screen says so. Only the check when the app starts announces it.
  final bool isAnnounced;
}

final releasesProvider = Provider<Releases>((ref) => const GitHubReleases());

/// Opens a web page in the browser. Says whether it could.
final pageOpenerProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (page) => launchUrl(page, mode: LaunchMode.externalApplication),
);

/// Whether the app looks for a newer version a few seconds after it starts. Set where it starts,
/// so that tests stay offline.
final checksForUpdatesAtStartProvider = Provider<bool>((ref) => false);

final updatesProvider = NotifierProvider<UpdateCheck, UpdateState>(
  UpdateCheck.new,
);

class UpdateCheck extends Notifier<UpdateState> {
  @override
  UpdateState build() => const NotChecked();

  /// Looks for a newer version than this one. The check when the app starts is quiet: it
  /// announces a newer version, unless that one was ignored, and nothing else.
  Future<void> check({bool isAtStart = false}) async {
    if (state is Checking) return;
    state = const Checking();
    UpdateState found;
    try {
      final release = await ref.read(releasesProvider).latest();
      final ignored = ref.read(settingsProvider).ignoredUpdate;
      found = release.version.isNewerThan(appVersion)
          ? UpdateAvailable(
              release,
              isAnnounced: isAtStart && release.version.toString() != ignored,
            )
          : const UpToDate();
    } on Exception {
      found = const CouldNotCheck();
    }
    if (ref.mounted) state = found;
  }

  /// Opens the download page of the newer version, and stops announcing it.
  Future<void> open() async {
    if (state case UpdateAvailable(:final release)) {
      later();
      await ref.read(pageOpenerProvider)(release.page);
    }
  }

  /// Stops announcing the newer version until the app starts again.
  void later() {
    if (state case UpdateAvailable(:final release)) {
      state = UpdateAvailable(release, isAnnounced: false);
    }
  }

  /// Stops announcing the newer version, also when the app starts again. A version after it is
  /// announced.
  void ignore() {
    if (state case UpdateAvailable(:final release)) {
      ref
          .read(settingsProvider.notifier)
          .ignoreUpdate(release.version.toString());
      later();
    }
  }
}

/// The newer version that the main screen announces, if any.
final announcedUpdateProvider = Provider<Version?>(
  (ref) => switch (ref.watch(updatesProvider)) {
    UpdateAvailable(:final release, isAnnounced: true) => release.version,
    _ => null,
  },
);
