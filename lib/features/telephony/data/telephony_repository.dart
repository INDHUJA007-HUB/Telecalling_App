import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/result.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/call_repository.dart';

/// Repository facade under `features/telephony` delegating to [CallRepository]
/// so outbound Exotel/Plivo calls and call logs share a single source of truth.
abstract interface class TelephonyRepository {
  /// Initiates an outbound call (`POST /calls` / configured telephony start).
  Future<Result<StartCallResult>> initiateCall({
    required String clientRequestId,
    String? leadId,
    String? followUpId,
    String? phone,
  });

  /// Fetches cursor-paginated call history (`GET /calls`).
  Future<Result<CursorPage<Call>>> getCallLogs({
    bool pendingOnly = false,
    int limit = 20,
    String? cursor,
  });

  /// Fetches the latest state for a single call (`GET /calls/{id}`).
  Future<Result<Call>> getCallStatus(String callId);
}

/// Default [TelephonyRepository] backed by [callRepositoryProvider].
class DefaultTelephonyRepository implements TelephonyRepository {
  /// Creates a [DefaultTelephonyRepository].
  const DefaultTelephonyRepository(this._callRepository);

  final CallRepository _callRepository;

  @override
  Future<Result<StartCallResult>> initiateCall({
    required String clientRequestId,
    String? leadId,
    String? followUpId,
    String? phone,
  }) {
    return _callRepository.startCall(
      clientRequestId: clientRequestId,
      leadId: leadId,
      followUpId: followUpId,
      phone: phone,
    );
  }

  @override
  Future<Result<CursorPage<Call>>> getCallLogs({
    bool pendingOnly = false,
    int limit = 20,
    String? cursor,
  }) {
    return _callRepository.getCalls(
      pendingOnly: pendingOnly,
      limit: limit,
      cursor: cursor,
    );
  }

  @override
  Future<Result<Call>> getCallStatus(String callId) {
    return _callRepository.getCall(callId);
  }
}

/// Provider exposing [TelephonyRepository] backed by [callRepositoryProvider].
final telephonyRepositoryProvider = Provider<TelephonyRepository>((ref) {
  return DefaultTelephonyRepository(ref.watch(callRepositoryProvider));
});
