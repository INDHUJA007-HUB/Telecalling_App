import 'package:test/test.dart';
import 'package:myconnect_api/myconnect_api.dart';


/// tests for AccountApi
void main() {
  final instance = MyconnectApi().getAccountApi();

  group(AccountApi, () {
    // Activate an account with a one-time code and set a password
    //
    //Future<AuthActivatePost200Response> authActivatePost(AuthActivatePostRequest authActivatePostRequest) async
    test('test authActivatePost', () async {
      // TODO
    });

    // Sign in
    //
    //Future<AuthActivatePost200Response> authLoginPost(AuthLoginPostRequest authLoginPostRequest) async
    test('test authLoginPost', () async {
      // TODO
    });

    // Revoke the current token
    //
    //Future authLogoutPost() async
    test('test authLogoutPost', () async {
      // TODO
    });

    // Set Available or Unavailable (on_a_call is backend-only)
    //
    //Future<Profile> meAvailabilityPatch(MeAvailabilityPatchRequest meAvailabilityPatchRequest) async
    test('test meAvailabilityPatch', () async {
      // TODO
    });

    // Current employee profile
    //
    //Future<Profile> meGet() async
    test('test meGet', () async {
      // TODO
    });

  });
}
