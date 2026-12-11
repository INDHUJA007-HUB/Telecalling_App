import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/core/config/app_config.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/features/documents/application/document_service.dart';
import 'package:myconnect/features/documents/data/document_models.dart';
import 'package:myconnect/features/documents/data/document_repository.dart';
import 'package:myconnect/features/documents/presentation/documents_screen.dart';
import 'package:myconnect/features/profile/presentation/profile_screen.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:open_filex/open_filex.dart';

class _MockDocumentRepository extends Mock implements DocumentRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      PickedUploadFile(
        name: 'fallback.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
        sizeBytes: 3,
      ),
    );
  });

  group('Phase 4 DocumentService', () {
    test(
      'uploads via pre-signed S3 ticket with progress and completes record',
      () async {
        final repo = _MockDocumentRepository();
        final file = PickedUploadFile(
          name: 'proposal.pdf',
          bytes: Uint8List.fromList([37, 80, 68, 70]),
          sizeBytes: 4,
          mimeType: 'application/pdf',
        );
        final createdDoc = DocumentItem(
          id: 'doc_500',
          name: 'proposal.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 4,
          uploadedAt: DateTime.utc(2026, 4, 1, 10, 0),
          storageKey: 'private/branch_1/docs/doc_500.pdf',
        );

        when(
          () => repo.presignUpload(
            file: file,
            leadId: 'lead_10',
            customerId: null,
          ),
        ).thenAnswer(
          (_) async => Success(
            PresignedUploadTicket(
              documentId: 'doc_500',
              uploadUrl: 'https://s3.ap-south-1.amazonaws.com/bucket/doc_500',
              headers: {'Content-Type': 'application/pdf'},
              storageKey: createdDoc.storageKey,
            ),
          ),
        );

        when(
          () => repo.uploadToPresignedUrl(
            uploadUrl: 'https://s3.ap-south-1.amazonaws.com/bucket/doc_500',
            file: file,
            headers: const {'Content-Type': 'application/pdf'},
            onProgress: any(named: 'onProgress'),
          ),
        ).thenAnswer((invocation) async {
          final cb = invocation.namedArguments[#onProgress]
              as TransferProgressCallback?;
          cb?.call(0.5);
          cb?.call(1.0);
          return const Success<void>(null);
        });

        when(() => repo.completeUpload('doc_500'))
            .thenAnswer((_) async => Success(createdDoc));

        final container = ProviderContainer(
          overrides: [documentRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        final progressValues = <double>[];
        final result = await container.read(documentServiceProvider).uploadFile(
              file,
              leadId: 'lead_10',
              onProgress: progressValues.add,
            );

        expect(result, isA<Success<DocumentItem>>());
        expect((result as Success<DocumentItem>).value.id, 'doc_500');
        expect(progressValues, [0.5, 1.0]);
      },
    );

    test(
      'falls back to Laravel multipart upload when presign-upload returns 404',
      () async {
        final repo = _MockDocumentRepository();
        final file = PickedUploadFile(
          name: 'kyc.png',
          bytes: Uint8List.fromList([1, 2, 3, 4]),
          sizeBytes: 4,
          mimeType: 'image/png',
        );
        final multipartDoc = DocumentItem(
          id: 'doc_501',
          name: 'kyc.png',
          mimeType: 'image/png',
          sizeBytes: 4,
          uploadedAt: DateTime.utc(2026, 4, 1, 10, 5),
        );

        when(
          () => repo.presignUpload(
            file: file,
            leadId: null,
            customerId: 'cust_5',
          ),
        ).thenAnswer(
          (_) async => const Failure(
            AppError(
              code: AppErrorCode.notFound,
              message: 'Endpoint not enabled',
              statusCode: 404,
            ),
          ),
        );

        when(
          () => repo.uploadMultipart(
            file: file,
            leadId: null,
            customerId: 'cust_5',
            onProgress: any(named: 'onProgress'),
          ),
        ).thenAnswer((_) async => Success(multipartDoc));

        final container = ProviderContainer(
          overrides: [documentRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        final result = await container.read(documentServiceProvider).uploadFile(
              file,
              customerId: 'cust_5',
            );

        expect(result, isA<Success<DocumentItem>>());
        expect((result as Success<DocumentItem>).value.id, 'doc_501');
      },
    );

    test(
      'openDocument fetches fresh temporary signed URL before download & OpenFilex',
      () async {
        final repo = _MockDocumentRepository();
        final doc = DocumentItem(
          id: 'doc_900',
          name: 'agreement.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 1200,
          uploadedAt: DateTime.utc(2026, 4, 1, 11, 0),
        );
        final tempFile = File('${Directory.systemTemp.path}/doc_900_test.pdf');
        await tempFile.writeAsBytes([1, 2, 3]);
        addTearDown(() async {
          if (tempFile.existsSync()) {
            await tempFile.delete();
          }
        });

        String? openedPath;

        when(() => repo.getSignedViewUrl('doc_900')).thenAnswer(
          (_) async => Success(
            SignedDocumentUrl(
              url: 'https://s3.ap-south-1.amazonaws.com/bucket/doc_900?sig=abc',
              expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
            ),
          ),
        );
        when(
          () => repo.downloadFromSignedUrl(
            signedUrl:
                'https://s3.ap-south-1.amazonaws.com/bucket/doc_900?sig=abc',
            destinationPath: any(named: 'destinationPath'),
            onProgress: any(named: 'onProgress'),
          ),
        ).thenAnswer((_) async => Success(tempFile.path));

        final container = ProviderContainer(
          overrides: [
            documentRepositoryProvider.overrideWithValue(repo),
            documentFileOpenerProvider.overrideWithValue((
              String path, {
              String? mimeType,
            }) async {
              openedPath = path;
              return OpenResult(type: ResultType.done);
            }),
          ],
        );
        addTearDown(container.dispose);

        final result =
            await container.read(documentServiceProvider).openDocument(doc);

        expect(result, isA<Success<String>>());
        expect(openedPath, tempFile.path);
        verify(() => repo.getSignedViewUrl('doc_900')).called(1);
      },
    );

    testWidgets(
      'DocumentsScreen handles upload failure retry and opens signed private doc',
      (tester) async {
        final repo = _MockDocumentRepository();
        final pickedFile = PickedUploadFile(
          name: 'quote.pdf',
          bytes: Uint8List.fromList([37, 80, 68, 70]),
          sizeBytes: 4096,
          mimeType: 'application/pdf',
        );
        final uploadedDoc = DocumentItem(
          id: 'doc_77',
          name: 'quote.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 4096,
          uploadedAt: DateTime.utc(2026, 4, 1, 12, 0),
        );

        var presignAttempts = 0;
        when(() => repo.listDocuments(leadId: null, customerId: null))
            .thenAnswer((_) async => const Success<List<DocumentItem>>([]));
        when(
          () => repo.presignUpload(
            file: pickedFile,
            leadId: null,
            customerId: null,
          ),
        ).thenAnswer((_) async {
          presignAttempts++;
          if (presignAttempts == 1) {
            return const Failure(
              AppError(
                code: AppErrorCode.network,
                message: 'Upload interrupted. Check network.',
              ),
            );
          }
          return Success(
            PresignedUploadTicket(
              documentId: 'doc_77',
              uploadUrl: 'https://s3.ap-south-1.amazonaws.com/bucket/doc_77',
            ),
          );
        });
        when(
          () => repo.uploadToPresignedUrl(
            uploadUrl: 'https://s3.ap-south-1.amazonaws.com/bucket/doc_77',
            file: pickedFile,
            headers: const <String, String>{},
            onProgress: any(named: 'onProgress'),
          ),
        ).thenAnswer((_) async => const Success<void>(null));
        when(() => repo.completeUpload('doc_77'))
            .thenAnswer((_) async => Success(uploadedDoc));

        String? openedDocPath;
        when(() => repo.getSignedViewUrl('doc_77')).thenAnswer(
          (_) async => Success(
            SignedDocumentUrl(
              url: 'https://s3.ap-south-1.amazonaws.com/bucket/doc_77?sig=ok',
              expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
            ),
          ),
        );
        when(
          () => repo.downloadFromSignedUrl(
            signedUrl:
                'https://s3.ap-south-1.amazonaws.com/bucket/doc_77?sig=ok',
            destinationPath: any(named: 'destinationPath'),
            onProgress: any(named: 'onProgress'),
          ),
        ).thenAnswer((invocation) async {
          final dest = invocation.namedArguments[#destinationPath] as String;
          return Success(dest);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              documentRepositoryProvider.overrideWithValue(repo),
              documentFilePickerProvider.overrideWithValue(
                () async => pickedFile,
              ),
              documentFileOpenerProvider.overrideWithValue((
                String path, {
                String? mimeType,
              }) async {
                openedDocPath = path;
                return OpenResult(type: ResultType.done);
              }),
            ],
            child: const MaterialApp(home: DocumentsScreen()),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('No documents uploaded'), findsOneWidget);

        await tester.tap(find.byKey(const Key('document_pick_upload_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('document_upload_error_banner')),
          findsOneWidget,
        );
        expect(find.text('Upload interrupted. Check network.'), findsOneWidget);

        await tester.tap(find.byKey(const Key('document_retry_upload_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('document_item_doc_77')), findsOneWidget);
        expect(find.text('quote.pdf'), findsOneWidget);

        await tester.tap(find.byKey(const Key('document_open_doc_77')));
        await tester.pumpAndSettle();

        expect(openedDocPath, isNotNull);
        verify(() => repo.getSignedViewUrl('doc_77')).called(1);
      },
    );

    test('signed URLs are rejected when expired and never cached across fetches', () async {
      final repo = _MockDocumentRepository();
      var callCount = 0;

      when(() => repo.getSignedViewUrl('doc_cache_check')).thenAnswer((_) async {
        callCount++;
        if (callCount == 1) {
          return Success(
            SignedDocumentUrl(
              url: 'https://s3.ap-south-1.amazonaws.com/private/doc?expired=1',
              expiresAt: DateTime.now().toUtc().subtract(const Duration(seconds: 5)),
            ),
          );
        }
        return Success(
          SignedDocumentUrl(
            url: 'https://s3.ap-south-1.amazonaws.com/private/doc?v=$callCount',
            expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
          ),
        );
      });

      final container = ProviderContainer(
        overrides: [documentRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final service = container.read(documentServiceProvider);

      final expiredResult = await service.fetchSignedUrl('doc_cache_check');
      expect(expiredResult, isA<Failure<SignedDocumentUrl>>());

      final firstFresh = await service.fetchSignedUrl('doc_cache_check');
      final secondFresh = await service.fetchSignedUrl('doc_cache_check');

      expect((firstFresh as Success<SignedDocumentUrl>).value.url, contains('v=2'));
      expect((secondFresh as Success<SignedDocumentUrl>).value.url, contains('v=3'));
      verify(() => repo.getSignedViewUrl('doc_cache_check')).called(3);
    });

    testWidgets('hides Documents entry in live mode when feature flag is off and blocks API calls', (
      tester,
    ) async {
      expect(AppConfig.enableDocuments, isFalse);
      expect(AppConfig.isDocumentsEnabled, isTrue); // mock mode default

      final profileRepo = _MockProfileRepository();
      final callRepo = _MockCallRepository();
      final docRepo = _MockDocumentRepository();
      when(() => profileRepo.getMe())
          .thenAnswer((_) => MockProfileRepository().getMe());
      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );

      // 1) Flag disabled (live mode default): Profile hides tile & DocumentsScreen stays offline.
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            documentsFeatureEnabledProvider.overrideWithValue(false),
            profileRepositoryProvider.overrideWithValue(profileRepo),
            callRepositoryProvider.overrideWithValue(callRepo),
            documentRepositoryProvider.overrideWithValue(docRepo),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_documents_tile')), findsNothing);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            documentsFeatureEnabledProvider.overrideWithValue(false),
            documentRepositoryProvider.overrideWithValue(docRepo),
          ],
          child: const MaterialApp(home: DocumentsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Documents unavailable'), findsOneWidget);
      verifyNever(() => docRepo.listDocuments(
            leadId: any(named: 'leadId'),
            customerId: any(named: 'customerId'),
          ));

      // 2) Flag enabled (mock mode): Profile exposes tile as expected.
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            documentsFeatureEnabledProvider.overrideWithValue(true),
            profileRepositoryProvider.overrideWithValue(profileRepo),
            callRepositoryProvider.overrideWithValue(callRepo),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_documents_tile')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('profile_documents_tile')), findsOneWidget);
    });

    test('recording security: Call model and all employee screens/APIs never expose recording URLs', () {
      // 1) Generated Call JSON schema contains zero recording fields.
      final serialized = Call(
        id: 'call_1',
        direction: CallDirection.outbound,
        status: CallStatus.ended,
        dispositionRequired: false,
      ).toJson();
      final offendingJsonKeys = serialized.keys
          .where((k) => k.toLowerCase().contains('recording'))
          .toList();
      expect(offendingJsonKeys, isEmpty);

      // 2) Scan non-generated app sources (screens, models, endpoints, repositories, services)
      // to guarantee zero recording URL fields or recording endpoints exist.
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final forbiddenPattern = RegExp(
        r'(recording_url|recordingUrl|recordingSignedUrl|recording_key|recordingKey|/admin/calls/.*/recording)',
        caseSensitive: false,
      );
      final violations = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final source = entity.readAsStringSync();
        if (forbiddenPattern.hasMatch(source)) {
          violations.add(entity.path);
        }
      }
      expect(
        violations,
        isEmpty,
        reason: 'Call recordings are admin-web only and must never appear in employee app files.',
      );
    });
  });
}
