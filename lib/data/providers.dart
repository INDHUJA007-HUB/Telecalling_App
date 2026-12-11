import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../core/config/app_config.dart';
import '../features/auth/application/auth_controller.dart';
import '../services/session_store.dart';
import 'api/dio_client.dart';
import 'repositories/activity_repository.dart';
import 'repositories/auth_repository.dart';
import 'repositories/call_repository.dart';
import 'repositories/customer_repository.dart';
import 'repositories/device_repository.dart';
import 'repositories/followup_repository.dart';
import 'repositories/lead_repository.dart';
import 'repositories/live_auth_repository.dart';
import 'repositories/mock_auth_repository.dart';
import 'repositories/profile_repository.dart';

/// Whether `API_MODE` is `mock` (overridable in tests to verify live-mode UI).
final isMockModeProvider = Provider<bool>((ref) => AppConfig.isMock);

/// Whether Private Documents are enabled (`mock` mode or `ENABLE_DOCUMENTS=true`).
final documentsFeatureEnabledProvider =
    Provider<bool>((ref) => AppConfig.isDocumentsEnabled);

/// Secure session token storage provider.
final sessionStoreProvider = Provider<SessionStore>((ref) {
  return SecureSessionStore();
});

/// Generated OpenAPI Dio client provider (used in `live` mode).
final myconnectApiProvider = Provider<MyconnectApi>((ref) {
  return createMyconnectApi(
    sessionStore: ref.watch(sessionStoreProvider),
    onUnauthenticated: () =>
        ref.read(authControllerProvider.notifier).handleSessionExpired(),
  );
});

/// Authentication repository provider (`mock` vs `live` via [AppConfig.apiMode]).
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final sessionStore = ref.watch(sessionStoreProvider);
  if (AppConfig.isMock) {
    return MockAuthRepository(sessionStore: sessionStore);
  }
  return LiveAuthRepository(
    accountApi: ref.watch(myconnectApiProvider).getAccountApi(),
    sessionStore: sessionStore,
  );
});

/// Profile & Today repository provider (`mock` vs `live` via [AppConfig.apiMode]).
final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  if (AppConfig.isMock) {
    return MockProfileRepository();
  }
  final api = ref.watch(myconnectApiProvider);
  return LiveProfileRepository(
    accountApi: api.getAccountApi(),
    crmApi: api.getCRMApi(),
  );
});

/// Lead repository provider (`mock` vs `live` via [AppConfig.apiMode]).
final leadRepositoryProvider = Provider<LeadRepository>((ref) {
  if (AppConfig.isMock) {
    return MockLeadRepository();
  }
  return LiveLeadRepository(
    crmApi: ref.watch(myconnectApiProvider).getCRMApi(),
  );
});

/// Customer repository provider (`mock` vs `live` via [AppConfig.apiMode]).
final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  if (AppConfig.isMock) {
    return MockCustomerRepository();
  }
  return LiveCustomerRepository(
    crmApi: ref.watch(myconnectApiProvider).getCRMApi(),
  );
});

/// Call repository provider (`mock` vs `live` via [AppConfig.apiMode]).
final callRepositoryProvider = Provider<CallRepository>((ref) {
  if (AppConfig.isMock) {
    return MockCallRepository(persistPendingInPrefs: true);
  }
  return LiveCallRepository(
    callsApi: ref.watch(myconnectApiProvider).getCallsApi(),
  );
});

/// Follow-up repository provider (`mock` vs `live` via [AppConfig.apiMode]).
final followUpRepositoryProvider = Provider<FollowUpRepository>((ref) {
  if (AppConfig.isMock) {
    return MockFollowUpRepository();
  }
  return LiveFollowUpRepository(
    tasksApi: ref.watch(myconnectApiProvider).getTasksApi(),
  );
});

/// Activity repository provider (`mock` vs `live` via [AppConfig.apiMode]).
final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  if (AppConfig.isMock) {
    return const MockActivityRepository();
  }
  return LiveActivityRepository(
    tasksApi: ref.watch(myconnectApiProvider).getTasksApi(),
  );
});

/// Device FCM token repository provider (`mock` vs `live` via [AppConfig.apiMode]).
final deviceRepositoryProvider = Provider<DeviceRepository>((ref) {
  if (AppConfig.isMock) {
    return MockDeviceRepository();
  }
  return LiveDeviceRepository(
    devicesApi: ref.watch(myconnectApiProvider).getDevicesApi(),
  );
});
