import 'package:myconnect_api/myconnect_api.dart';

import '../../core/errors.dart';
import '../../core/result.dart';
import '../api/dio_client.dart';
import 'mock_auth_repository.dart';
import 'response_sanity.dart';

/// Repository for employee profile, availability, and the Today dashboard.
abstract interface class ProfileRepository {
  /// Fetches the signed-in employee's profile (`GET /me`).
  Future<Result<Profile>> getMe();

  /// Updates availability (`available` or `unavailable`) via `PATCH /me/availability`.
  Future<Result<Profile>> setAvailability(Availability availability);

  /// Fetches the Today aggregate (`GET /me/today`).
  Future<Result<Today>> getToday();
}

/// Live [ProfileRepository] backed by [AccountApi] and [CRMApi].
class LiveProfileRepository implements ProfileRepository {
  /// Creates a [LiveProfileRepository].
  const LiveProfileRepository({
    required this._accountApi,
    required this._crmApi,
  });

  final AccountApi _accountApi;
  final CRMApi _crmApi;

  @override
  Future<Result<Profile>> getMe() => runApiCall(() async {
        final response = await _accountApi.meGet();
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.serverError,
            message: 'Empty profile response.',
          );
        }
        return sanitizeProfile(data);
      });

  @override
  Future<Result<Profile>> setAvailability(Availability availability) {
    final mapped = switch (availability) {
      Availability.available =>
        MeAvailabilityPatchRequestAvailabilityEnum.available,
      Availability.unavailable =>
        MeAvailabilityPatchRequestAvailabilityEnum.unavailable,
      Availability.onACall ||
      Availability.unknownDefaultOpenApi =>
        null,
    };
    if (mapped == null) {
      return Future.value(
        const Failure(
          AppError(
            code: AppErrorCode.validationFailed,
            message: 'Only available or unavailable can be set by the user.',
            details: {
              'fields': {
                'availability': ['Invalid availability selection.'],
              },
            },
            statusCode: 422,
          ),
        ),
      );
    }

    return runApiCall(() async {
      final response = await _accountApi.meAvailabilityPatch(
        meAvailabilityPatchRequest:
            MeAvailabilityPatchRequest(availability: mapped),
      );
      final data = response.data;
      if (data == null) {
        throw const AppError(
          code: AppErrorCode.serverError,
          message: 'Empty availability response.',
        );
      }
      return sanitizeProfile(data);
    });
  }

  @override
  Future<Result<Today>> getToday() => runApiCall(() async {
        final response = await _crmApi.meTodayGet();
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.serverError,
            message: 'Empty today response.',
          );
        }
        return sanitizeToday(data);
      });
}

/// Synthetic [ProfileRepository] for `API_MODE=mock`.
class MockProfileRepository implements ProfileRepository {
  /// Creates a [MockProfileRepository].
  MockProfileRepository({
    Availability initialAvailability = Availability.available,
    this._pendingCallId,
    this._pendingOutcome,
  }) : _availability = initialAvailability;

  Availability _availability;
  final String? _pendingCallId;
  final Call? _pendingOutcome;

  @override
  Future<Result<Profile>> getMe() async {
    return Success(
      buildMockProfile(
        availability: _availability,
        pendingCallId: _pendingCallId,
      ),
    );
  }

  @override
  Future<Result<Profile>> setAvailability(Availability availability) async {
    if (availability != Availability.available &&
        availability != Availability.unavailable) {
      return const Failure(
        AppError(
          code: AppErrorCode.validationFailed,
          message: 'Only available or unavailable can be set.',
          statusCode: 422,
        ),
      );
    }
    _availability = availability;
    return Success(
      buildMockProfile(
        availability: _availability,
        pendingCallId: _pendingCallId,
      ),
    );
  }

  @override
  Future<Result<Today>> getToday() async {
    final now = DateTime.now().toUtc();
    return Success(
      Today(
        pendingOutcome: _pendingOutcome,
        assignedLeads: [
          Lead(
            id: 'lead_101',
            customerId: 'cust_101',
            customerName: 'Aarav Sharma',
            phoneMasked: '+91 98••• ••210',
            status: LeadStatus.new_,
            nextAction: 'Initial discovery call',
            nextActionAt: now.add(const Duration(hours: 1)),
          ),
          Lead(
            id: 'lead_102',
            customerId: 'cust_102',
            customerName: 'Priya Nair',
            phoneMasked: '+91 97••• ••415',
            status: LeadStatus.interested,
            nextAction: 'Share pricing plan',
            nextActionAt: now.add(const Duration(hours: 3)),
          ),
        ],
        callbacksDueToday: [
          FollowUp(
            id: 'fu_201',
            status: FollowUpStatus.scheduled,
            dueAt: now.add(const Duration(hours: 2)),
            leadId: 'lead_102',
            customerId: 'cust_102',
            customerName: 'Priya Nair',
            reason: FollowUpReasonEnum.callbackRequested,
            notes: 'Requested demo call after 4 PM IST.',
          ),
        ],
        overdueFollowUps: [
          FollowUp(
            id: 'fu_200',
            status: FollowUpStatus.overdue,
            dueAt: now.subtract(const Duration(hours: 3)),
            leadId: 'lead_103',
            customerId: 'cust_103',
            customerName: 'Rohan Kulkarni',
            reason: FollowUpReasonEnum.missedCall,
            notes: 'Missed inbound call from central line.',
          ),
        ],
      ),
    );
  }
}
