import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:nexo_domain/nexo_domain.dart';

/// Describes the machine Nexo is running on.
///
/// The name is shown to the user and sent to a peer **over the authenticated
/// pairing channel only** — never in a LAN discovery announcement, which is
/// visible to every device on the network including ones the user has never
/// paired with.
final class LocalDeviceInfo {
  const LocalDeviceInfo({required this.name, required this.platform});

  final String name;
  final DevicePlatform platform;

  static Future<LocalDeviceInfo> load() async {
    final info = DeviceInfoPlugin();

    if (Platform.isMacOS) {
      final mac = await info.macOsInfo;
      return LocalDeviceInfo(
        name: mac.computerName,
        platform: DevicePlatform.macos,
      );
    }
    if (Platform.isAndroid) {
      final android = await info.androidInfo;
      // `model` is far more recognisable to a person than `device`.
      return LocalDeviceInfo(
        name: android.model,
        platform: DevicePlatform.android,
      );
    }

    // Nexo only supports macOS and Android today. Rather than guess, say so —
    // the domain layer already carries `unknown` for forward compatibility.
    return LocalDeviceInfo(
      name: Platform.localHostname,
      platform: DevicePlatform.unknown,
    );
  }

  /// The certificate common name for this device's identity.
  ///
  /// Deliberately not the user-facing name: the certificate is long-lived and
  /// public to any peer on the network, while the device name is personal and
  /// may change.
  String get certificateCommonName => 'nexo-${platform.wire.toLowerCase()}';
}
