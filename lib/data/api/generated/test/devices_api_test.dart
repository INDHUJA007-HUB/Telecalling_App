import 'package:test/test.dart';
import 'package:myconnect_api/myconnect_api.dart';


/// tests for DevicesApi
void main() {
  final instance = MyconnectApi().getDevicesApi();

  group(DevicesApi, () {
    // Remove this device's FCM token (call on logout)
    //
    //Future meDevicesDelete(String fcmToken) async
    test('test meDevicesDelete', () async {
      // TODO
    });

    // Register or refresh this device's FCM token
    //
    //Future meDevicesPost(MeDevicesPostRequest meDevicesPostRequest) async
    test('test meDevicesPost', () async {
      // TODO
    });

  });
}
