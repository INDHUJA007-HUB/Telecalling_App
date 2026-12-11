import 'package:test/test.dart';
import 'package:myconnect_api/myconnect_api.dart';


/// tests for CRMApi
void main() {
  final instance = MyconnectApi().getCRMApi();

  group(CRMApi, () {
    // Customer profile (only if the employee has access)
    //
    //Future<Customer> customersIdGet(String id) async
    test('test customersIdGet', () async {
      // TODO
    });

    // Customer timeline (calls, notes, follow-ups), newest first
    //
    //Future<CustomersIdInteractionsGet200Response> customersIdInteractionsGet(String id, { int limit, String cursor }) async
    test('test customersIdInteractionsGet', () async {
      // TODO
    });

    // Assigned leads (sorted by next_action_at asc, then id)
    //
    //Future<LeadsGet200Response> leadsGet({ String q, LeadStatus status, int limit, String cursor }) async
    test('test leadsGet', () async {
      // TODO
    });

    // Lead detail
    //
    //Future<LeadDetail> leadsIdGet(String id) async
    test('test leadsIdGet', () async {
      // TODO
    });

    // Dashboard aggregate
    //
    //Future<Today> meTodayGet() async
    test('test meTodayGet', () async {
      // TODO
    });

  });
}
