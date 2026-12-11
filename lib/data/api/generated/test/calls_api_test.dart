import 'package:test/test.dart';
import 'package:myconnect_api/myconnect_api.dart';


/// tests for CallsApi
void main() {
  final instance = MyconnectApi().getCallsApi();

  group(CallsApi, () {
    // Call history; use disposition=pending to find calls awaiting an outcome
    //
    //Future<CallsGet200Response> callsGet({ String disposition, int limit, String cursor }) async
    test('test callsGet', () async {
      // TODO
    });

    // Save the business outcome (one transaction: outcome, timeline entry, callback)
    //
    //Future<Call> callsIdDispositionPut(String id, DispositionRequest dispositionRequest) async
    test('test callsIdDispositionPut', () async {
      // TODO
    });

    // Call detail and current technical status
    //
    //Future<Call> callsIdGet(String id) async
    test('test callsIdGet', () async {
      // TODO
    });

    // Start an outbound call (lead call or manual dial)
    //
    // Atomic on the server. Same client_request_id returns the existing call with 200. Blocked with 409 DISPOSITION_REQUIRED while an outcome is pending. 
    //
    //Future<Call> callsPost(CallCreate callCreate) async
    test('test callsPost', () async {
      // TODO
    });

  });
}
