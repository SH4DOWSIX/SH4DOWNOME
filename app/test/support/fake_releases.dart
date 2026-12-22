import 'dart:io';

import 'package:sh4downome/data/updates.dart';

/// Releases as a test wants them, without going online.
class FakeReleases implements Releases {
  FakeReleases(this.latestVersion);

  Version latestVersion;

  /// As when there is no connection.
  var isOffline = false;

  final page = Uri.parse(
    'https://github.com/SH4DOWSIX/SH4DOWNOME/releases/tag/v5.0.1',
  );

  @override
  Future<Release> latest() async {
    if (isOffline) throw const SocketException('No connection');
    return Release(latestVersion, page);
  }
}
