import 'package:sh4downome/engine/rust_engine.dart';

/// The real engine. `cargo xtask check` builds its library first. Load it once in a test file.
Future<RustEngine> loadRealEngine() =>
    RustEngine.load(library: '../engine/target/debug/sh4downome_bridge.dll');
