import 'package:myconnect_api/myconnect_api.dart';

import '../../core/errors.dart';
import '../../core/result.dart';
import '../api/dio_client.dart';
import 'response_sanity.dart';

/// Repository for assigned leads and lead details.
abstract interface class LeadRepository {
  /// Fetches cursor-paginated leads assigned to the signed-in employee.
  Future<Result<CursorPage<Lead>>> getLeads({
    String? query,
    LeadStatus? status,
    int limit = 20,
    String? cursor,
  });

  /// Fetches full detail for lead [id].
  Future<Result<LeadDetail>> getLeadDetail(String id);
}

/// Live [LeadRepository] backed by [CRMApi].
class LiveLeadRepository implements LeadRepository {
  /// Creates a [LiveLeadRepository].
  const LiveLeadRepository({required this._crmApi});

  final CRMApi _crmApi;

  @override
  Future<Result<CursorPage<Lead>>> getLeads({
    String? query,
    LeadStatus? status,
    int limit = 20,
    String? cursor,
  }) =>
      runApiCall(() async {
        final response = await _crmApi.leadsGet(
          q: query,
          status: status,
          limit: limit,
          cursor: cursor,
        );
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.serverError,
            message: 'Empty leads response.',
          );
        }
        return CursorPage<Lead>(
          items: [for (final item in data.data) sanitizeLead(item)],
          nextCursor: data.nextCursor,
        );
      });

  @override
  Future<Result<LeadDetail>> getLeadDetail(String id) => runApiCall(() async {
        final response = await _crmApi.leadsIdGet(id: id);
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.notFound,
            message: 'Lead not found.',
            statusCode: 404,
          );
        }
        return sanitizeLeadDetail(data);
      });
}

/// Synthetic [LeadRepository] for `API_MODE=mock`.
class MockLeadRepository implements LeadRepository {
  /// Creates a [MockLeadRepository].
  MockLeadRepository({List<LeadDetail>? seedLeads})
      : _leads = seedLeads ?? _defaultLeads();

  final List<LeadDetail> _leads;

  static List<LeadDetail> _defaultLeads() {
    final now = DateTime.now().toUtc();
    return [
      LeadDetail(
        id: 'lead_101',
        customerId: 'cust_101',
        customerName: 'Aarav Sharma',
        phoneMasked: '+91 98••• ••210',
        status: LeadStatus.new_,
        nextAction: 'Initial discovery call',
        nextActionAt: now.add(const Duration(hours: 1)),
        source_: 'Website',
        notes: 'Inquired about annual plan for 12 seats.',
        customer: Customer(
          id: 'cust_101',
          name: 'Aarav Sharma',
          phone: '+919876501210',
          email: 'aarav.sharma@example.in',
          city: 'Bengaluru',
          tags: const ['priority', 'inbound-web'],
        ),
      ),
      LeadDetail(
        id: 'lead_102',
        customerId: 'cust_102',
        customerName: 'Priya Nair',
        phoneMasked: '+91 97••• ••415',
        status: LeadStatus.interested,
        nextAction: 'Share pricing plan',
        nextActionAt: now.add(const Duration(hours: 3)),
        lastContactedAt: now.subtract(const Duration(days: 1)),
        source_: 'Referral',
        notes: 'Interested in quarterly billing.',
        customer: Customer(
          id: 'cust_102',
          name: 'Priya Nair',
          email: 'priya.nair@example.in',
          city: 'Kochi',
          tags: const ['warm'],
        ),
      ),
      LeadDetail(
        id: 'lead_103',
        customerId: 'cust_103',
        customerName: 'Rohan Kulkarni',
        phoneMasked: '+91 99••• ••801',
        status: LeadStatus.callbackPending,
        nextAction: 'Callback requested',
        nextActionAt: now.subtract(const Duration(hours: 3)),
        lastContactedAt: now.subtract(const Duration(days: 2)),
        source_: 'Campaign',
        notes: 'Prefers evening calls.',
        customer: Customer(
          id: 'cust_103',
          name: 'Rohan Kulkarni',
          city: 'Pune',
          tags: const ['callback'],
        ),
      ),
      ..._extraMockLeads(now),
    ];
  }

  static List<LeadDetail> _extraMockLeads(DateTime now) {
    const names = [
      'Sneha Patel',
      'Vikram Desai',
      'Meera Iyer',
      'Karthik Reddy',
      'Divya Menon',
      'Arjun Malhotra',
      'Neha Joshi',
      'Siddharth Rao',
      'Pooja Gupta',
      'Rahul Verma',
      'Kavya Krishnan',
      'Nikhil Bansal',
      'Anjali Chatterjee',
      'Manish Tiwari',
      'Ritika Kapoor',
      'Suresh Babu',
      'Tanvi Deshmukh',
      'Gaurav Sinha',
      'Shruti Hegde',
      'Deepak Choudhary',
      'Lakshmi Narayanan',
      'Pranav Kulkarni',
    ];
    const statuses = [
      LeadStatus.new_,
      LeadStatus.contacted,
      LeadStatus.interested,
      LeadStatus.callbackPending,
      LeadStatus.converted,
      LeadStatus.notInterested,
    ];
    return List<LeadDetail>.generate(names.length, (index) {
      final num = 104 + index;
      final suffix = (300 + index).toString().padLeft(3, '0');
      final status = statuses[index % statuses.length];
      return LeadDetail(
        id: 'lead_$num',
        customerId: 'cust_$num',
        customerName: names[index],
        phoneMasked: '+91 98••• ••$suffix',
        status: status,
        nextAction: 'Follow up #${index + 1}',
        nextActionAt: now.add(Duration(hours: index + 4)),
        source_: index.isEven ? 'Website' : 'Partner',
        notes: 'Synthetic lead record #$num.',
        customer: Customer(
          id: 'cust_$num',
          name: names[index],
          city: index.isEven ? 'Bengaluru' : 'Hyderabad',
          tags: const ['synthetic'],
        ),
      );
    });
  }

  @override
  Future<Result<CursorPage<Lead>>> getLeads({
    String? query,
    LeadStatus? status,
    int limit = 20,
    String? cursor,
  }) async {
    var filtered = _leads.where((lead) {
      if (status != null && lead.status != status) {
        return false;
      }
      if (query != null && query.trim().isNotEmpty) {
        final q = query.trim().toLowerCase();
        return lead.customerName.toLowerCase().contains(q) ||
            lead.phoneMasked.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final offset = int.tryParse(cursor ?? '0') ?? 0;
    final safeOffset = offset.clamp(0, filtered.length);
    final end = (safeOffset + limit).clamp(0, filtered.length);
    final slice = filtered
        .sublist(safeOffset, end)
        .map(
          (d) => Lead(
            id: d.id,
            customerId: d.customerId,
            customerName: d.customerName,
            phoneMasked: d.phoneMasked,
            status: d.status,
            nextAction: d.nextAction,
            nextActionAt: d.nextActionAt,
            lastContactedAt: d.lastContactedAt,
          ),
        )
        .toList();
    final nextCursor = end < filtered.length ? '$end' : null;
    return Success(CursorPage<Lead>(items: slice, nextCursor: nextCursor));
  }

  @override
  Future<Result<LeadDetail>> getLeadDetail(String id) async {
    if (id == 'forbidden_lead') {
      return const Failure(
        AppError(
          code: AppErrorCode.forbidden,
          message: 'You do not have access to this lead.',
          statusCode: 403,
        ),
      );
    }
    for (final lead in _leads) {
      if (lead.id == id) {
        return Success(lead);
      }
    }
    return const Failure(
      AppError(
        code: AppErrorCode.notFound,
        message: 'Lead not found.',
        statusCode: 404,
      ),
    );
  }
}
