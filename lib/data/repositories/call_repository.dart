import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors.dart';
import '../../core/result.dart';
import '../api/dio_client.dart';
import 'response_sanity.dart';

/// Result of `POST /calls`, distinguishing a newly created call (201) from an
/// idempotent retry hit (200).
class StartCallResult {
  /// Creates a [StartCallResult].
  const StartCallResult({
    required this.call,
    required this.alreadyExisted,
  });

  /// The reserved or existing call record.
  final Call call;

  /// `true` when the server returned HTTP 200 for a repeated `client_request_id`.
  final bool alreadyExisted;
}

/// Repository for starting calls, polling call status, and saving outcomes.
abstract interface class CallRepository {
  /// Starts an outbound call (`POST /calls`).
  ///
  /// Exactly one of [leadId], [followUpId], or [phone] must be provided.
  Future<Result<StartCallResult>> startCall({
    required String clientRequestId,
    String? leadId,
    String? followUpId,
    String? phone,
  });

  /// Lists calls (`GET /calls`), optionally filtered to pending outcomes.
  Future<Result<CursorPage<Call>>> getCalls({
    bool pendingOnly = false,
    int limit = 20,
    String? cursor,
  });

  /// Fetches a single call's current technical status (`GET /calls/{id}`).
  Future<Result<Call>> getCall(String id);

  /// Saves the business disposition (`PUT /calls/{id}/disposition`).
  Future<Result<Call>> saveDisposition({
    required String callId,
    required Disposition disposition,
    String? notes,
    DateTime? callbackAt,
  });
}

/// Live [CallRepository] backed by [CallsApi].
class LiveCallRepository implements CallRepository {
  /// Creates a [LiveCallRepository].
  const LiveCallRepository({required this._callsApi});

  final CallsApi _callsApi;

  @override
  Future<Result<StartCallResult>> startCall({
    required String clientRequestId,
    String? leadId,
    String? followUpId,
    String? phone,
  }) {
    final targetError = _validateCallTarget(
      leadId: leadId,
      followUpId: followUpId,
      phone: phone,
    );
    if (targetError != null) {
      return Future.value(Failure(targetError));
    }

    return runApiCall(() async {
      final response = await _callsApi.callsPost(
        callCreate: CallCreate(
          clientRequestId: clientRequestId,
          leadId: leadId,
          followUpId: followUpId,
          phone: phone,
        ),
      );
      final data = response.data;
      if (data == null) {
        throw const AppError(
          code: AppErrorCode.serverError,
          message: 'Empty call response.',
        );
      }
      return StartCallResult(
        call: sanitizeCall(data),
        alreadyExisted: response.statusCode == 200,
      );
    });
  }

  @override
  Future<Result<CursorPage<Call>>> getCalls({
    bool pendingOnly = false,
    int limit = 20,
    String? cursor,
  }) =>
      runApiCall(() async {
        final response = await _callsApi.callsGet(
          disposition: pendingOnly ? 'pending' : null,
          limit: limit,
          cursor: cursor,
        );
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.serverError,
            message: 'Empty calls response.',
          );
        }
        return CursorPage<Call>(
          items: [for (final item in data.data) sanitizeCall(item)],
          nextCursor: data.nextCursor,
        );
      });

  @override
  Future<Result<Call>> getCall(String id) => runApiCall(() async {
        final response = await _callsApi.callsIdGet(id: id);
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.notFound,
            message: 'Call not found.',
            statusCode: 404,
          );
        }
        return sanitizeCall(data);
      });

  @override
  Future<Result<Call>> saveDisposition({
    required String callId,
    required Disposition disposition,
    String? notes,
    DateTime? callbackAt,
  }) {
    final validationError = _validateDisposition(
      disposition: disposition,
      callbackAt: callbackAt,
    );
    if (validationError != null) {
      return Future.value(Failure(validationError));
    }

    return runApiCall(() async {
      final response = await _callsApi.callsIdDispositionPut(
        id: callId,
        dispositionRequest: DispositionRequest(
          disposition: disposition,
          notes: notes,
          callbackAt: callbackAt?.toUtc(),
        ),
      );
      final data = response.data;
      if (data == null) {
        throw const AppError(
          code: AppErrorCode.serverError,
          message: 'Empty disposition response.',
        );
      }
      return sanitizeCall(data);
    });
  }
}

/// Synthetic [CallRepository] for `API_MODE=mock`.
///
/// Simulates:
/// - `connecting -> answered -> ended` with `disposition_required = true`
/// - `409 DISPOSITION_REQUIRED` when a pending call exists
/// - `409 EMPLOYEE_BUSY` when an active call is in progress
/// - idempotent return (`alreadyExisted = true`) for repeated `clientRequestId`
class MockCallRepository implements CallRepository {
  static const _pendingPrefKey = 'mock_pending_outcome_call_v1';

  /// Creates a [MockCallRepository].
  ///
  /// Set [persistPendingInPrefs] to `true` in live app providers so an unsaved
  /// pending call survives app restarts in mock mode.
  MockCallRepository({
    List<Call>? initialCalls,
    this.persistPendingInPrefs = false,
  }) : _calls = List<Call>.of(initialCalls ?? _defaultHistory());

  final List<Call> _calls;

  /// Whether pending calls are persisted to [SharedPreferences] in mock mode.
  final bool persistPendingInPrefs;
  final Map<String, String> _callIdByRequestId = {};
  bool _persistedLoaded = false;
  int _nextId = 500;

  static List<Call> _defaultHistory() {
    final now = DateTime.now().toUtc();
    return [
      Call(
        id: 'call_401',
        direction: CallDirection.outbound,
        status: CallStatus.ended,
        leadId: 'lead_102',
        customerId: 'cust_102',
        customerName: 'Priya Nair',
        counterpartyPhoneMasked: '+91 97••• ••415',
        startedAt: now.subtract(const Duration(hours: 2)),
        answeredAt: now.subtract(const Duration(hours: 2) - const Duration(seconds: 5)),
        endedAt: now.subtract(const Duration(hours: 2) - const Duration(minutes: 2)),
        durationSeconds: 115,
        dispositionRequired: false,
        disposition: Disposition.interested,
        notes: 'Discussed quarterly pricing.',
      ),
    ];
  }

  @override
  Future<Result<StartCallResult>> startCall({
    required String clientRequestId,
    String? leadId,
    String? followUpId,
    String? phone,
  }) async {
    final targetError = _validateCallTarget(
      leadId: leadId,
      followUpId: followUpId,
      phone: phone,
    );
    if (targetError != null) {
      return Failure(targetError);
    }

    await _restorePersistedPending();

    // 1. Idempotency check takes precedence over pending/busy guards.
    final existingId = _callIdByRequestId[clientRequestId];
    if (existingId != null) {
      final existing = _findCall(existingId);
      if (existing != null) {
        return Success(StartCallResult(call: existing, alreadyExisted: true));
      }
    }

    // 2. Pending outcome blocks new outbound calls.
    for (final call in _calls) {
      if (call.dispositionRequired) {
        return Failure(
          AppError(
            code: AppErrorCode.dispositionRequired,
            message: 'Save the pending outcome first.',
            details: {'pending_call_id': call.id},
            statusCode: 409,
          ),
        );
      }
    }

    // 3. Active call blocks concurrent outbound calls.
    for (final call in _calls) {
      if (call.status == CallStatus.reserved ||
          call.status == CallStatus.connecting ||
          call.status == CallStatus.answered) {
        return const Failure(
          AppError(
            code: AppErrorCode.employeeBusy,
            message: 'Employee already has an active call.',
            statusCode: 409,
          ),
        );
      }
    }

    final id = 'call_${++_nextId}';
    final created = Call(
      id: id,
      direction: CallDirection.outbound,
      status: CallStatus.connecting,
      leadId: leadId,
      customerId: leadId != null ? 'cust_${leadId.split('_').last}' : null,
      customerName: leadId != null ? 'Aarav Sharma' : null,
      counterpartyPhoneMasked:
          phone != null ? _maskPhone(phone) : '+91 98••• ••210',
      startedAt: DateTime.now().toUtc(),
      dispositionRequired: false,
    );

    _calls.insert(0, created);
    _callIdByRequestId[clientRequestId] = id;
    return Success(StartCallResult(call: created, alreadyExisted: false));
  }

  @override
  Future<Result<CursorPage<Call>>> getCalls({
    bool pendingOnly = false,
    int limit = 20,
    String? cursor,
  }) async {
    await _restorePersistedPending();
    final filtered = pendingOnly
        ? _calls.where((c) => c.dispositionRequired).toList()
        : List<Call>.of(_calls);
    final offset = int.tryParse(cursor ?? '0') ?? 0;
    final safeOffset = offset.clamp(0, filtered.length);
    final end = (safeOffset + limit).clamp(0, filtered.length);
    final nextCursor = end < filtered.length ? '$end' : null;
    return Success(
      CursorPage<Call>(
        items: filtered.sublist(safeOffset, end),
        nextCursor: nextCursor,
      ),
    );
  }

  @override
  Future<Result<Call>> getCall(String id) async {
    await _restorePersistedPending();
    final index = _calls.indexWhere((c) => c.id == id);
    if (index == -1) {
      return const Failure(
        AppError(
          code: AppErrorCode.notFound,
          message: 'Call not found.',
          statusCode: 404,
        ),
      );
    }

    final current = _calls[index];
    final now = DateTime.now().toUtc();
    final terminalOutcome = _terminalOutcomeForPhone(current.counterpartyPhoneMasked);
    final updated = switch (current.status) {
      CallStatus.reserved || CallStatus.connecting => terminalOutcome != null
          ? Call(
              id: current.id,
              direction: current.direction,
              status: terminalOutcome,
              leadId: current.leadId,
              customerId: current.customerId,
              customerName: current.customerName,
              counterpartyPhoneMasked: current.counterpartyPhoneMasked,
              startedAt: current.startedAt,
              endedAt: now,
              dispositionRequired: false,
            )
          : Call(
              id: current.id,
              direction: current.direction,
              status: CallStatus.answered,
              leadId: current.leadId,
              customerId: current.customerId,
              customerName: current.customerName,
              counterpartyPhoneMasked: current.counterpartyPhoneMasked,
              startedAt: current.startedAt,
              answeredAt: now,
              dispositionRequired: false,
            ),
      CallStatus.answered => Call(
          id: current.id,
          direction: current.direction,
          status: CallStatus.ended,
          leadId: current.leadId,
          customerId: current.customerId,
          customerName: current.customerName,
          counterpartyPhoneMasked: current.counterpartyPhoneMasked,
          startedAt: current.startedAt,
          answeredAt: current.answeredAt ?? now,
          endedAt: now,
          durationSeconds: 42,
          dispositionRequired: true,
        ),
      _ => current,
    };
    _calls[index] = updated;
    if (updated.dispositionRequired) {
      await _persistPending(updated);
    }
    return Success(updated);
  }

  static CallStatus? _terminalOutcomeForPhone(String? masked) {
    if (masked == null) {
      return null;
    }
    if (masked.endsWith('000')) {
      return CallStatus.busy;
    }
    if (masked.endsWith('111')) {
      return CallStatus.unanswered;
    }
    if (masked.endsWith('222')) {
      return CallStatus.failed;
    }
    return null;
  }

  @override
  Future<Result<Call>> saveDisposition({
    required String callId,
    required Disposition disposition,
    String? notes,
    DateTime? callbackAt,
  }) async {
    final validationError = _validateDisposition(
      disposition: disposition,
      callbackAt: callbackAt,
    );
    if (validationError != null) {
      return Failure(validationError);
    }

    await _restorePersistedPending();

    final index = _calls.indexWhere((c) => c.id == callId);
    if (index == -1) {
      return const Failure(
        AppError(
          code: AppErrorCode.notFound,
          message: 'Call not found.',
          statusCode: 404,
        ),
      );
    }

    final current = _calls[index];
    final updated = Call(
      id: current.id,
      direction: current.direction,
      status: current.status,
      leadId: current.leadId,
      customerId: current.customerId,
      customerName: current.customerName,
      counterpartyPhoneMasked: current.counterpartyPhoneMasked,
      startedAt: current.startedAt,
      answeredAt: current.answeredAt,
      endedAt: current.endedAt,
      durationSeconds: current.durationSeconds,
      dispositionRequired: false,
      disposition: disposition,
      notes: notes,
    );
    _calls[index] = updated;
    await _clearPersistedPending();
    return Success(updated);
  }

  Future<void> _restorePersistedPending() async {
    if (!persistPendingInPrefs || _persistedLoaded) {
      return;
    }
    _persistedLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pendingPrefKey);
      if (raw == null || raw.trim().isEmpty) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return;
      }
      final pending = Call.fromJson(decoded);
      if (!pending.dispositionRequired) {
        return;
      }
      if (_calls.every((c) => c.id != pending.id)) {
        _calls.insert(0, pending);
      }
    } on MissingPluginException {
      // SharedPreferences is unavailable in non-plugin unit test environments.
    } on FormatException {
      // Ignore corrupt persisted mock pending state.
    }
  }

  Future<void> _persistPending(Call call) async {
    if (!persistPendingInPrefs) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_pendingPrefKey, jsonEncode(call.toJson()));
    } on MissingPluginException {
      // SharedPreferences is unavailable in non-plugin unit test environments.
    }
  }

  Future<void> _clearPersistedPending() async {
    if (!persistPendingInPrefs) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_pendingPrefKey);
    } on MissingPluginException {
      // SharedPreferences is unavailable in non-plugin unit test environments.
    }
  }

  Call? _findCall(String id) {
    for (final call in _calls) {
      if (call.id == id) {
        return call;
      }
    }
    return null;
  }

  static String _maskPhone(String e164) {
    if (e164.length < 6) {
      return e164;
    }
    final prefix = e164.substring(0, 5);
    final suffix = e164.substring(e164.length - 3);
    return '$prefix••• ••$suffix';
  }
}

AppError? _validateCallTarget({
  String? leadId,
  String? followUpId,
  String? phone,
}) {
  final count = [leadId, followUpId, phone]
      .where((v) => v != null && v.trim().isNotEmpty)
      .length;
  if (count != 1) {
    return const AppError(
      code: AppErrorCode.validationFailed,
      message: 'Provide exactly one of lead_id, follow_up_id, or phone.',
      details: {
        'fields': {
          'target': ['Provide exactly one of lead_id, follow_up_id, or phone.'],
        },
      },
      statusCode: 422,
    );
  }
  return null;
}

AppError? _validateDisposition({
  required Disposition disposition,
  DateTime? callbackAt,
}) {
  if (disposition == Disposition.callbackRequested) {
    if (callbackAt == null || !callbackAt.toUtc().isAfter(DateTime.now().toUtc())) {
      return const AppError(
        code: AppErrorCode.validationFailed,
        message: 'A future callback date and time is required.',
        details: {
          'fields': {
            'callback_at': ['Must be a date and time in the future.'],
          },
        },
        statusCode: 422,
      );
    }
  }
  return null;
}
