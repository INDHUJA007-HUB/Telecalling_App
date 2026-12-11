import 'package:test/test.dart';
import 'package:myconnect_api/myconnect_api.dart';


/// tests for TasksApi
void main() {
  final instance = MyconnectApi().getTasksApi();

  group(TasksApi, () {
    // Follow-ups and callback tasks (sorted by due_at asc)
    //
    //Future<FollowUpsGet200Response> followUpsGet({ FollowUpStatus status, int limit, String cursor }) async
    test('test followUpsGet', () async {
      // TODO
    });

    // Complete or reschedule a follow-up
    //
    //Future<FollowUp> followUpsIdPatch(String id, FollowUpPatch followUpPatch) async
    test('test followUpsIdPatch', () async {
      // TODO
    });

    // Personal activity counts and recent calls (same definitions as web reports)
    //
    //Future<Activity> meActivityGet({ String range }) async
    test('test meActivityGet', () async {
      // TODO
    });

  });
}
