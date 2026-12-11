import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/formatters.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/api/dio_client.dart';
import 'package:myconnect/data/repositories/activity_repository.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/data/repositories/customer_repository.dart';
import 'package:myconnect/data/repositories/followup_repository.dart';
import 'package:myconnect/data/repositories/lead_repository.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';

class _RouteAdapter implements HttpClientAdapter {
  _RouteAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  RequestOptions? lastRequest;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    lastRequest = options;
    return _handler(options);
  }
}

ResponseBody _json(Object body, [int statusCode = 200]) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('Live Repositories Parsing, Unknown Enums & Error Envelope Mapping', () {
    test(
      'parses profile, today, leads (search/status/cursor), lead detail, customer, interactions, follow-ups, activity cleanly',
      () async {
        final sessionStore = MemorySessionStore();
        await sessionStore.saveSession(token: 'live_tok', profileId: '1');

        final adapter = _RouteAdapter((options) async {
          switch (options.path) {
            case '/me':
              return _json({
                'id': '1',
                'name': 'Ananya Verma',
                'role': 'employee',
                'branch': {'id': '10', 'name': 'Mumbai'},
                'team': null,
                'extension': '101',
                'availability': 'available',
                'pending_call_id': null,
              });
            case '/me/today':
              return _json({
                'pending_outcome': null,
                'assigned_leads': [
                  {
                    'id': '55',
                    'customer_id': '88',
                    'customer_name': 'Priya Nair',
                    'phone_masked': '+91 97••• ••415',
                    'status': 'interested',
                  },
                ],
                'callbacks_due_today': [],
                'overdue_follow_ups': [],
              });
            case '/leads':
              expect(options.uri.queryParameters['q'], 'Priya');
              expect(options.uri.queryParameters['status'], 'interested');
              expect(options.uri.queryParameters['cursor'], 'cur_1');
              return _json({
                'data': [
                  {
                    'id': '55',
                    'customer_id': '88',
                    'customer_name': 'Priya Nair',
                    'phone_masked': '+91 97••• ••415',
                    'status': 'interested',
                  },
                ],
                'next_cursor': 'cur_2',
              });
            case '/leads/55':
              return _json({
                'id': '55',
                'customer_id': '88',
                'customer_name': 'Priya Nair',
                'phone_masked': '+91 97••• ••415',
                'status': 'interested',
                'source': 'Website',
                'notes': 'Warm prospect',
                'customer': {
                  'id': '88',
                  'name': 'Priya Nair',
                  'email': 'priya@example.com',
                  'city': 'Mumbai',
                  'tags': ['Enterprise'],
                },
              });
            case '/customers/88':
              return _json({
                'id': '88',
                'name': 'Priya Nair',
                'tags': ['Enterprise'],
              });
            case '/customers/88/interactions':
              return _json({
                'data': [
                  {
                    'id': '901',
                    'type': 'call',
                    'occurred_at': '2026-04-01T10:00:00Z',
                    'summary': 'Discussed onboarding.',
                    'call_status': 'ended',
                    'disposition': 'interested',
                    'employee_name': 'Ananya Verma',
                  },
                ],
                'next_cursor': null,
              });
            case '/follow-ups':
              return _json({
                'data': [
                  {
                    'id': '301',
                    'status': 'scheduled',
                    'due_at': '2026-04-02T11:00:00Z',
                    'customer_name': 'Priya Nair',
                    'reason': 'callback_requested',
                  },
                ],
                'next_cursor': null,
              });
            case '/me/activity':
              return _json({
                'range': 'week',
                'counts': {
                  'outbound_calls': 12,
                  'answered_calls': 8,
                  'completed_follow_ups': 4,
                  'conversions': 2,
                },
                'recent_calls': [],
              });
            default:
              throw StateError('Unhandled path: ${options.path}');
          }
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://live.test.local/api/v1',
          httpClientAdapter: adapter,
        );

        final profileRepo = LiveProfileRepository(
          accountApi: api.getAccountApi(),
          crmApi: api.getCRMApi(),
        );
        final leadRepo = LiveLeadRepository(crmApi: api.getCRMApi());
        final customerRepo = LiveCustomerRepository(crmApi: api.getCRMApi());
        final followUpRepo = LiveFollowUpRepository(tasksApi: api.getTasksApi());
        final activityRepo = LiveActivityRepository(tasksApi: api.getTasksApi());

        final me = await profileRepo.getMe();
        expect((me as Success<Profile>).value.name, 'Ananya Verma');

        final today = await profileRepo.getToday();
        expect((today as Success<Today>).value.assignedLeads, hasLength(1));

        final leads = await leadRepo.getLeads(
          query: 'Priya',
          status: LeadStatus.interested,
          cursor: 'cur_1',
        );
        final leadsPage = (leads as Success<CursorPage<Lead>>).value;
        expect(leadsPage.items.first.customerName, 'Priya Nair');
        expect(leadsPage.nextCursor, 'cur_2');

        final detail = await leadRepo.getLeadDetail('55');
        expect((detail as Success<LeadDetail>).value.customer?.city, 'Mumbai');

        final customer = await customerRepo.getCustomer('88');
        expect((customer as Success<Customer>).value.tags, ['Enterprise']);

        final timeline = await customerRepo.getInteractions('88');
        expect(
          (timeline as Success<CursorPage<Interaction>>).value.items.first.callStatus,
          CallStatus.ended,
        );

        final followUps = await followUpRepo.getFollowUps();
        expect(
          (followUps as Success<CursorPage<FollowUp>>).value.items.first.reason,
          FollowUpReasonEnum.callbackRequested,
        );

        final activity = await activityRepo.getActivity(range: 'week');
        expect((activity as Success<Activity>).value.counts.outboundCalls, 12);
      },
    );

    test(
      'unknown enum values from backend do not crash and map to safe defaults',
      () async {
        final sessionStore = MemorySessionStore();
        final adapter = _RouteAdapter((options) async {
          if (options.path == '/me') {
            return _json({
              'id': '1',
              'name': 'User',
              'role': 'future_super_role',
              'branch': {'id': '1', 'name': 'HQ'},
              'extension': '101',
              'availability': 'future_break_state',
            });
          }
          if (options.path == '/leads') {
            return _json({
              'data': [
                {
                  'id': '7',
                  'customer_id': '8',
                  'customer_name': 'Lead',
                  'phone_masked': '+91 98••• ••000',
                  'status': 'future_pipeline_stage',
                },
              ],
              'next_cursor': null,
            });
          }
          return _json({
            'id': '9',
            'direction': 'future_dir',
            'status': 'future_ring_state',
            'disposition_required': false,
            'disposition': 'future_disposition',
          });
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://live.test.local/api/v1',
          httpClientAdapter: adapter,
        );

        final profile = await LiveProfileRepository(
          accountApi: api.getAccountApi(),
          crmApi: api.getCRMApi(),
        ).getMe();
        final p = (profile as Success<Profile>).value;
        expect(p.role, ProfileRoleEnum.unknownDefaultOpenApi);
        expect(p.availability, Availability.unknownDefaultOpenApi);

        final leads = await LiveLeadRepository(crmApi: api.getCRMApi()).getLeads();
        final lead = (leads as Success<CursorPage<Lead>>).value.items.first;
        expect(lead.status, LeadStatus.unknownDefaultOpenApi);
        expect(formatLeadStatus(lead.status), 'Unknown');

        final call = await LiveCallRepository(callsApi: api.getCallsApi()).getCall('9');
        final c = (call as Success<Call>).value;
        expect(c.status, CallStatus.unknownDefaultOpenApi);
        expect(formatCallStatus(c.status), 'Unknown');
        expect(formatDisposition(c.disposition), 'No outcome');
      },
    );

    test(
      'maps 403, 404, 409 DISPOSITION_REQUIRED, 409 EMPLOYEE_BUSY, and 422 field errors accurately',
      () async {
        final sessionStore = MemorySessionStore();
        var nextCode = 403;
        final adapter = _RouteAdapter((options) async {
          return switch (nextCode) {
            403 => _json(
                {'error': {'code': 'FORBIDDEN', 'message': 'Unauthorized.'}},
                403,
              ),
            404 => _json(
                {'error': {'code': 'NOT_FOUND', 'message': 'Not found.'}},
                404,
              ),
            4091 => _json(
                {
                  'error': {
                    'code': 'DISPOSITION_REQUIRED',
                    'message': 'Finish pending outcome.',
                    'details': {'pending_call_id': '44'},
                  },
                },
                409,
              ),
            4092 => _json(
                {
                  'error': {
                    'code': 'EMPLOYEE_BUSY',
                    'message': 'Already on an active call.',
                  },
                },
                409,
              ),
            _ => _json(
                {
                  'error': {
                    'code': 'VALIDATION_FAILED',
                    'message': 'Validation failed.',
                    'details': {
                      'fields': {
                        'callback_at': ['Callback must be in the future.'],
                      },
                    },
                  },
                },
                422,
              ),
          };
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://live.test.local/api/v1',
          httpClientAdapter: adapter,
        );
        final leadRepo = LiveLeadRepository(crmApi: api.getCRMApi());
        final callRepo = LiveCallRepository(callsApi: api.getCallsApi());

        final r403 = (await leadRepo.getLeadDetail('1')).errorOrNull!;
        expect(r403.code, AppErrorCode.forbidden);
        expect(r403.isNotAvailable, isTrue);

        nextCode = 404;
        final r404 = (await leadRepo.getLeadDetail('1')).errorOrNull!;
        expect(r404.code, AppErrorCode.notFound);
        expect(r404.isNotAvailable, isTrue);

        nextCode = 4091;
        final r409Pending = (await callRepo.startCall(
          clientRequestId: '550e8400-e29b-41d4-a716-446655440000',
          leadId: '1',
        ))
            .errorOrNull!;
        expect(r409Pending.code, AppErrorCode.dispositionRequired);
        expect(r409Pending.pendingCallId, '44');

        nextCode = 4092;
        final r409Busy = (await callRepo.startCall(
          clientRequestId: '550e8400-e29b-41d4-a716-446655440000',
          leadId: '1',
        ))
            .errorOrNull!;
        expect(r409Busy.code, AppErrorCode.employeeBusy);

        nextCode = 422;
        final r422 = (await callRepo.saveDisposition(
          callId: '44',
          disposition: Disposition.callbackRequested,
          callbackAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
        ))
            .errorOrNull!;
        expect(r422.code, AppErrorCode.validationFailed);
        expect(
          r422.primaryValidationMessage,
          'Callback must be in the future.',
        );
      },
    );
  });
}
