import 'package:myconnect_api/myconnect_api.dart';

import '../../core/errors.dart';
import '../../core/result.dart';
import '../api/dio_client.dart';
import 'response_sanity.dart';

/// Repository for customer profiles and interaction timelines.
abstract interface class CustomerRepository {
  /// Fetches a customer profile (`GET /customers/{id}`).
  Future<Result<Customer>> getCustomer(String id);

  /// Fetches cursor-paginated timeline interactions (`GET /customers/{id}/interactions`).
  Future<Result<CursorPage<Interaction>>> getInteractions(
    String customerId, {
    int limit = 20,
    String? cursor,
  });
}

/// Live [CustomerRepository] backed by [CRMApi].
class LiveCustomerRepository implements CustomerRepository {
  /// Creates a [LiveCustomerRepository].
  const LiveCustomerRepository({required this._crmApi});

  final CRMApi _crmApi;

  @override
  Future<Result<Customer>> getCustomer(String id) => runApiCall(() async {
        final response = await _crmApi.customersIdGet(id: id);
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.notFound,
            message: 'Customer not found.',
            statusCode: 404,
          );
        }
        return data;
      });

  @override
  Future<Result<CursorPage<Interaction>>> getInteractions(
    String customerId, {
    int limit = 20,
    String? cursor,
  }) =>
      runApiCall(() async {
        final response = await _crmApi.customersIdInteractionsGet(
          id: customerId,
          limit: limit,
          cursor: cursor,
        );
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.serverError,
            message: 'Empty interactions response.',
          );
        }
        return CursorPage<Interaction>(
          items: [for (final item in data.data) sanitizeInteraction(item)],
          nextCursor: data.nextCursor,
        );
      });
}

/// Synthetic [CustomerRepository] for `API_MODE=mock`.
class MockCustomerRepository implements CustomerRepository {
  /// Creates a [MockCustomerRepository].
  MockCustomerRepository({List<Interaction>? seedInteractions})
      : _interactions = seedInteractions;

  final List<Interaction>? _interactions;

  static final _customers = <String, Customer>{
    'cust_101': Customer(
      id: 'cust_101',
      name: 'Aarav Sharma',
      phone: '+919876501210',
      email: 'aarav.sharma@example.in',
      city: 'Bengaluru',
      tags: const ['priority', 'inbound-web'],
    ),
    'cust_102': Customer(
      id: 'cust_102',
      name: 'Priya Nair',
      email: 'priya.nair@example.in',
      city: 'Kochi',
      tags: const ['warm'],
    ),
    'cust_103': Customer(
      id: 'cust_103',
      name: 'Rohan Kulkarni',
      city: 'Pune',
      tags: const ['callback'],
    ),
  };

  @override
  Future<Result<Customer>> getCustomer(String id) async {
    if (id == 'forbidden_customer') {
      return const Failure(
        AppError(
          code: AppErrorCode.forbidden,
          message: 'You do not have access to this customer.',
          statusCode: 403,
        ),
      );
    }
    final customer = _customers[id] ?? _fallbackCustomer(id);
    if (customer == null) {
      return const Failure(
        AppError(
          code: AppErrorCode.notFound,
          message: 'Customer not found.',
          statusCode: 404,
        ),
      );
    }
    return Success(customer);
  }

  Customer? _fallbackCustomer(String id) {
    final match = RegExp(r'^cust_(\d+)$').firstMatch(id);
    if (match == null) {
      return null;
    }
    final num = int.tryParse(match.group(1) ?? '');
    if (num == null || num < 104 || num > 125) {
      return null;
    }
    return Customer(
      id: id,
      name: 'Customer #$num',
      city: num.isEven ? 'Bengaluru' : 'Hyderabad',
      tags: const ['synthetic'],
    );
  }

  @override
  Future<Result<CursorPage<Interaction>>> getInteractions(
    String customerId, {
    int limit = 20,
    String? cursor,
  }) async {
    if (customerId == 'forbidden_customer') {
      return const Failure(
        AppError(
          code: AppErrorCode.forbidden,
          message: 'You do not have access to this customer.',
          statusCode: 403,
        ),
      );
    }

    final all = _interactions ?? _defaultInteractions();
    final offset = int.tryParse(cursor ?? '0') ?? 0;
    final safeOffset = offset.clamp(0, all.length);
    final end = (safeOffset + limit).clamp(0, all.length);
    final nextCursor = end < all.length ? '$end' : null;
    return Success(
      CursorPage<Interaction>(
        items: all.sublist(safeOffset, end),
        nextCursor: nextCursor,
      ),
    );
  }

  static List<Interaction> _defaultInteractions() {
    final now = DateTime.now().toUtc();
    return [
      Interaction(
        id: 'int_1',
        type: InteractionTypeEnum.call,
        occurredAt: now.subtract(const Duration(hours: 2)),
        summary: 'Discussed annual plan pricing; asked for callback.',
        callStatus: CallStatus.ended,
        disposition: Disposition.interested,
        employeeName: 'Ananya Verma',
      ),
      Interaction(
        id: 'int_2',
        type: InteractionTypeEnum.note,
        occurredAt: now.subtract(const Duration(hours: 5)),
        summary: 'Prefers onboarding call after 4 PM IST.',
        employeeName: 'Ananya Verma',
      ),
      Interaction(
        id: 'int_3',
        type: InteractionTypeEnum.followUp,
        occurredAt: now.subtract(const Duration(days: 1)),
        summary: 'Scheduled callback at 4:00 PM IST.',
        employeeName: 'Ananya Verma',
      ),
      Interaction(
        id: 'int_4',
        type: InteractionTypeEnum.statusChange,
        occurredAt: now.subtract(const Duration(days: 2)),
        summary: 'Status changed from new to interested.',
        employeeName: 'Ananya Verma',
      ),
    ];
  }
}
