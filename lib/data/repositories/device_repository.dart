import 'package:myconnect_api/myconnect_api.dart';

import '../../core/result.dart';
import '../api/dio_client.dart';

/// Repository for registering and removing this device's FCM token.
abstract interface class DeviceRepository {
  /// Registers or refreshes the device FCM token (`POST /me/devices`).
  Future<Result<void>> registerDevice({
    required String fcmToken,
    String platform = 'android',
  });

  /// Removes the device FCM token (`DELETE /me/devices?fcm_token=...`).
  Future<Result<void>> removeDevice({required String fcmToken});
}

/// Live [DeviceRepository] backed by [DevicesApi].
class LiveDeviceRepository implements DeviceRepository {
  /// Creates a [LiveDeviceRepository].
  const LiveDeviceRepository({required this._devicesApi});

  final DevicesApi _devicesApi;

  @override
  Future<Result<void>> registerDevice({
    required String fcmToken,
    String platform = 'android',
  }) =>
      runApiCall(
        () => _devicesApi.meDevicesPost(
          meDevicesPostRequest: MeDevicesPostRequest(
            fcmToken: fcmToken,
            platform: platform == 'ios'
                ? MeDevicesPostRequestPlatformEnum.ios
                : MeDevicesPostRequestPlatformEnum.android,
          ),
        ),
      );

  @override
  Future<Result<void>> removeDevice({required String fcmToken}) =>
      runApiCall(() => _devicesApi.meDevicesDelete(fcmToken: fcmToken));
}

/// Synthetic [DeviceRepository] for `API_MODE=mock`.
class MockDeviceRepository implements DeviceRepository {
  /// Creates a [MockDeviceRepository].
  MockDeviceRepository();

  String? lastRegisteredToken;

  @override
  Future<Result<void>> registerDevice({
    required String fcmToken,
    String platform = 'android',
  }) async {
    lastRegisteredToken = fcmToken;
    return const Success<void>(null);
  }

  @override
  Future<Result<void>> removeDevice({required String fcmToken}) async {
    if (lastRegisteredToken == fcmToken) {
      lastRegisteredToken = null;
    }
    return const Success<void>(null);
  }
}
