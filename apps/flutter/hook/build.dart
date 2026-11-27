/// Builds the Rust library (`crates/squirken-frb`) and bundles it with the
/// app, on every platform: a Dart native-assets build hook, run by
/// `flutter run` / `flutter build` / `flutter test`. It replaces the old
/// cargokit plugin, so the app has no CocoaPods / Swift Package Manager
/// plugin of its own.
library;

import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    final workspace = input.packageRoot.resolve('../../');
    await FlutterRustBridgeNativeAssetsBuilder(
      cratePath: '../../crates/squirken-frb',
      // Share the workspace's target dir, so `cargo test` and the app reuse
      // each other's compiled dependencies.
      extraCargoEnvironmentVariables: {
        'CARGO_TARGET_DIR': workspace.resolve('target/').toFilePath(),
      },
    ).run(input: input, output: output);
  });
}
