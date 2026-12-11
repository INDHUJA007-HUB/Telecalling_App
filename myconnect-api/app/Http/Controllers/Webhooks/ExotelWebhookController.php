<?php

namespace App\Http\Controllers\Webhooks;

use App\Enums\CallInitiationState;
use App\Enums\CallStatus;
use App\Enums\RecordingStatus;
use App\Events\CallDispositionRequired;
use App\Events\CallUpdated;
use App\Http\Controllers\Controller;
use App\Jobs\IngestCallRecordingJob;
use App\Models\Call;
use App\Models\Recording;
use App\Models\Scopes\BranchScope;
use App\Models\User;
use App\Models\WebhookEvent;
use App\Services\Recordings\RecordingUrlValidator;
use Carbon\CarbonImmutable;
use Illuminate\Database\QueryException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use InvalidArgumentException;

/**
 * Handles signed, idempotent Exotel StatusCallback webhooks.
 */
class ExotelWebhookController extends Controller
{
    public function __construct(
        private readonly RecordingUrlValidator $urlValidator,
    ) {}

    public function status(Request $request): JsonResponse
    {
        $callSid = trim((string) $request->input('CallSid', ''));
        $statusRaw = strtolower(trim((string) $request->input('Status', '')));
        $eventType = strtolower(trim((string) $request->input('EventType', $statusRaw !== '' ? $statusRaw : 'status')));
        $dateUpdated = trim((string) $request->input('DateUpdated', ''));
        $callId = $request->query('call_id') ?: $request->input('CustomField');
        $recordingUrl = trim((string) $request->input('RecordingUrl', ''));
        $recordingDuration = is_numeric($request->input('RecordingDuration'))
            ? (int) $request->input('RecordingDuration')
            : null;

        $uniqueSeed = implode('|', [
            'exotel',
            $callSid !== '' ? $callSid : (string) $callId,
            $eventType,
            $statusRaw,
            $dateUpdated,
        ]);
        $uniqueKey = 'exotel_'.hash('sha256', $uniqueSeed);

        $sanitizedPayload = [
            'call_id' => is_numeric($callId) ? (int) $callId : null,
            'CallSid' => $callSid,
            'EventType' => $eventType,
            'Status' => $statusRaw,
            'Direction' => (string) $request->input('Direction', ''),
            'ConversationDuration' => is_numeric($request->input('ConversationDuration'))
                ? (int) $request->input('ConversationDuration')
                : null,
            'Duration' => is_numeric($request->input('Duration'))
                ? (int) $request->input('Duration')
                : null,
            'DateUpdated' => $dateUpdated,
            'Legs' => $this->sanitizeLegs($request->input('Legs')),
            'RecordingUrl' => $recordingUrl !== '' ? $recordingUrl : null,
            'RecordingDuration' => $recordingDuration,
        ];

        try {
            $event = WebhookEvent::query()->create([
                'unique_key' => $uniqueKey,
                'provider' => 'exotel',
                'event_type' => $eventType,
                'provider_call_uuid' => $callSid !== '' ? $callSid : null,
                'payload' => $sanitizedPayload,
                'received_at' => CarbonImmutable::now('UTC'),
            ]);
        } catch (QueryException) {
            return response()->json(['status' => 'duplicate'], 200);
        }

        $outcome = BranchScope::withoutBranchScope(function () use ($event, $sanitizedPayload, $callId, $callSid): array {
            return DB::transaction(function () use ($event, $sanitizedPayload, $callId, $callSid): array {
                /** @var WebhookEvent|null $lockedEvent */
                $lockedEvent = WebhookEvent::query()->whereKey($event->id)->lockForUpdate()->first();
                if ($lockedEvent === null || $lockedEvent->processed_at !== null) {
                    return ['call' => null, 'updated' => false, 'disposition_triggered' => false];
                }

                $call = null;
                if ($callSid !== '') {
                    $call = Call::query()->where('provider_request_uuid', $callSid)->first();
                }
                if ($call === null && is_numeric($callId) && (int) $callId > 0) {
                    $call = Call::query()->whereKey((int) $callId)->first();
                }

                if ($call === null) {
                    $lockedEvent->forceFill(['processed_at' => CarbonImmutable::now('UTC')])->save();

                    return ['call' => null, 'updated' => false, 'disposition_triggered' => false];
                }

                User::query()->whereKey($call->employee_id)->lockForUpdate()->first();

                /** @var Call $lockedCall */
                $lockedCall = Call::query()->whereKey($call->id)->lockForUpdate()->firstOrFail();

                $wasDispositionRequired = (bool) $lockedCall->disposition_required;
                $updated = $this->applyTransition($lockedCall, $sanitizedPayload);

                if ($updated) {
                    $lockedCall->save();
                }

                $lockedEvent->forceFill(['processed_at' => CarbonImmutable::now('UTC')])->save();

                $dispositionTriggered = ! $wasDispositionRequired
                    && $lockedCall->disposition_required
                    && $lockedCall->disposition_saved_at === null;

                return [
                    'call' => $lockedCall->fresh(),
                    'updated' => $updated,
                    'disposition_triggered' => $dispositionTriggered,
                ];
            });
        });

        if ($outcome['call'] !== null && $outcome['updated']) {
            CallUpdated::dispatch($outcome['call']);
        }

        if ($outcome['call'] !== null && $outcome['disposition_triggered']) {
            CallDispositionRequired::dispatch($outcome['call']);
        }

        if ($outcome['call'] !== null && $recordingUrl !== '') {
            $this->ingestRecording($outcome['call'], $callSid, $recordingUrl, $recordingDuration);
        }

        return response()->json(['status' => 'ok'], 200);
    }

    private function ingestRecording(Call $call, string $callSid, string $rawUrl, ?int $duration): void
    {
        if ($call->answered_at === null && $call->status !== CallStatus::Answered && $call->status !== CallStatus::Ended) {
            return;
        }

        try {
            $validatedUrl = $this->urlValidator->validate($rawUrl);
        } catch (InvalidArgumentException) {
            return;
        }

        $recordingId = $callSid !== '' ? $callSid : 'exotel-call-'.$call->id;
        $format = $this->resolveRecordingFormat($validatedUrl);
        $nowUtc = CarbonImmutable::now('UTC');

        try {
            $existing = Recording::query()->where('provider_recording_id', $recordingId)->first();

            if ($existing === null) {
                try {
                    $recording = Recording::query()->create([
                        'branch_id' => $call->branch_id,
                        'call_id' => $call->id,
                        'provider_recording_id' => $recordingId,
                        'storage_key' => null,
                        'status' => RecordingStatus::Pending,
                        'file_format' => $format,
                        'duration' => $duration,
                        'created_at' => $nowUtc,
                    ]);
                } catch (UniqueConstraintViolationException) {
                    $recording = Recording::query()
                        ->where('provider_recording_id', $recordingId)
                        ->firstOrFail();
                }
            } else {
                $recording = $existing;
            }

            if ($recording->status === RecordingStatus::Stored && is_string($recording->storage_key) && $recording->storage_key !== '') {
                return;
            }

            if ($recording->status === RecordingStatus::Failed) {
                $recording->forceFill([
                    'status' => RecordingStatus::Pending,
                    'file_format' => $format,
                    'duration' => $duration ?? $recording->duration,
                    'failure_reason' => null,
                ])->save();
            }

            IngestCallRecordingJob::dispatch($recording->id, $validatedUrl);
        } catch (QueryException) {
            return;
        }
    }

    private function resolveRecordingFormat(string $url): string
    {
        $path = strtolower((string) parse_url($url, PHP_URL_PATH));
        if (str_ends_with($path, '.wav')) {
            return 'wav';
        }

        return 'mp3';
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function applyTransition(Call $call, array $payload): bool
    {
        $now = CarbonImmutable::now('UTC');
        $changed = false;
        $callSid = trim((string) ($payload['CallSid'] ?? ''));

        if ($callSid !== '' && $call->provider_request_uuid === null) {
            $call->provider_request_uuid = $callSid;
            $call->initiation_state = CallInitiationState::Initiated;
            $changed = true;
        }

        $statusRaw = strtolower(trim((string) ($payload['Status'] ?? '')));
        $eventType = strtolower(trim((string) ($payload['EventType'] ?? '')));

        if ($eventType === 'answered' || $statusRaw === 'in-progress') {
            if (in_array($call->status, [CallStatus::Reserved, CallStatus::Connecting], true)) {
                $call->status = CallStatus::Answered;
                $call->answered_at ??= $now;
                $changed = true;
            }

            return $changed;
        }

        if (! in_array($statusRaw, ['completed', 'busy', 'no-answer', 'failed', 'canceled'], true)) {
            return $changed;
        }

        if ($call->status === CallStatus::Ended && $call->b_leg_reconciled_at !== null) {
            return $changed;
        }

        $conversationDuration = $payload['ConversationDuration'] ?? $payload['Duration'] ?? null;
        $secondLegCompleted = isset($payload['Legs'][1]['Status'])
            && strtolower((string) $payload['Legs'][1]['Status']) === 'completed';
        $customerAnswered = ($conversationDuration !== null && (int) $conversationDuration > 0)
            || $call->answered_at !== null
            || $secondLegCompleted;

        $call->ended_at ??= $now;
        $call->b_leg_reconciled_at ??= $now;
        $call->initiation_state = CallInitiationState::Initiated;

        if ($statusRaw === 'completed' && $customerAnswered) {
            $call->status = CallStatus::Ended;
            $call->answered_at ??= $now;
            if ($conversationDuration !== null && (int) $conversationDuration >= 0) {
                $call->duration_seconds = (int) $conversationDuration;
            }
            if ($call->disposition_saved_at === null) {
                $call->disposition_required = true;
            }
        } elseif ($statusRaw === 'busy') {
            $call->status = CallStatus::Busy;
            $call->disposition_required = false;
        } elseif ($statusRaw === 'failed') {
            $call->status = CallStatus::Failed;
            $call->disposition_required = false;
        } else {
            $call->status = CallStatus::Unanswered;
            $call->disposition_required = false;
        }

        return true;
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function sanitizeLegs(mixed $rawLegs): array
    {
        if (! is_array($rawLegs)) {
            return [];
        }

        $clean = [];
        foreach ($rawLegs as $leg) {
            if (! is_array($leg)) {
                continue;
            }
            $clean[] = [
                'Status' => isset($leg['Status']) ? (string) $leg['Status'] : null,
                'OnCallDuration' => is_numeric($leg['OnCallDuration'] ?? null)
                    ? (int) $leg['OnCallDuration']
                    : null,
                'AnsweredBy' => isset($leg['AnsweredBy']) ? (string) $leg['AnsweredBy'] : null,
            ];
        }

        return $clean;
    }
}
