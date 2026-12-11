<?php

namespace App\Http\Controllers\Webhooks;

use App\Enums\Availability;
use App\Enums\CallDirection;
use App\Enums\CallInitiationState;
use App\Enums\CallStatus;
use App\Events\CallDispositionRequired;
use App\Events\CallUpdated;
use App\Events\InboundCallReceived;
use App\Http\Controllers\Controller;
use App\Models\Call;
use App\Models\Scopes\BranchScope;
use App\Models\User;
use App\Models\WebhookEvent;
use App\Services\Telephony\CreateMissedCallFollowUp;
use App\Services\Telephony\EmployeeCallOccupancy;
use App\Services\Telephony\MatchInboundCustomer;
use App\Support\PhoneNormalizer;
use Carbon\CarbonImmutable;
use Illuminate\Database\QueryException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

/**
 * Handles the Exotel App Bazaar inbound call flow. The dashboard flow invokes:
 *
 *  - `connect` (Connect applet, "configure parameters dynamically via a URL"): resolves the
 *    caller's entered extension (or, without one, any available employee) and returns the
 *    Programmable Connect JSON payload with the employee's phone as `destination.numbers`. An
 *    empty numbers list tells Exotel not to dial, so the flow falls through to the Passthru.
 *  - `result` (Passthru applet after Connect): records the outcome — a connected conversation
 *    (disposition required) or a missed call (exactly one callback task via the unique
 *    `follow_ups.source_call_id` constraint).
 */
class ExotelInboundWebhookController extends Controller
{
    public function __construct(
        private readonly EmployeeCallOccupancy $occupancy,
        private readonly MatchInboundCustomer $customerMatcher,
        private readonly CreateMissedCallFollowUp $missedCallCreator,
    ) {}

    /**
     * Connect-applet endpoint: returns the Programmable Connect JSON payload carrying the
     * employee number to dial, or an empty `destination.numbers` list to skip the dial.
     */
    public function connect(Request $request): JsonResponse|Response
    {
        if (
            $request->has('registered_phone')
            || $request->has('employee_id')
            || $request->has('branch_id')
            || $request->has('dial_to')
            || $request->has('destination')
        ) {
            return $this->plain('', 403);
        }

        $configuredInbound = PhoneNormalizer::normalize(config('services.exotel.inbound_number'));
        if ($configuredInbound === null) {
            return $this->plain('', 500);
        }

        $toNumber = PhoneNormalizer::normalize($this->firstInput($request, ['CallTo', 'To']));
        if ($toNumber === null || ! hash_equals($configuredInbound, $toNumber)) {
            return $this->plain('', 403);
        }

        $callerPhone = PhoneNormalizer::normalize($this->firstInput($request, ['CallFrom', 'From']));
        if ($callerPhone === null) {
            return $this->plain('', 422);
        }

        $callSid = trim($this->firstInput($request, ['CallSid']));
        if ($callSid === '') {
            return $this->plain('', 422);
        }

        $digits = trim($this->firstInput($request, ['digits', 'Digits']));
        $validDigits = preg_match('/^\d{1,6}$/', $digits) === 1;

        $outcome = BranchScope::withoutBranchScope(function () use ($callSid, $callerPhone, $digits, $validDigits): array {
            return DB::transaction(function () use ($callSid, $callerPhone, $digits, $validDigits): array {
                // With an extension -> route to that employee; without one -> ring any available
                // employee (round-robin by least-recently-assigned).
                $employee = $validDigits
                    ? $this->resolveEmployeeByExtension($digits)
                    : $this->selectAvailableEmployee();

                $call = $this->findOrCreateInboundCall($callSid, $callerPhone);

                /** @var Call $lockedCall */
                $lockedCall = Call::query()->whereKey($call->id)->lockForUpdate()->firstOrFail();

                $nowUtc = CarbonImmutable::now('UTC');

                if (! in_array($lockedCall->status, [CallStatus::Reserved, CallStatus::Connecting], true)) {
                    return ['action' => 'hangup', 'call' => $lockedCall];
                }

                // Idempotent replay: return the already-routed number without duplicating state
                if ($lockedCall->employee_id !== null || $lockedCall->dial_started_at !== null) {
                    if (
                        $employee !== null
                        && $lockedCall->employee_id === $employee->id
                        && PhoneNormalizer::isValidE164($employee->registered_phone)
                    ) {
                        return ['action' => 'dial', 'call' => $lockedCall, 'employee_phone' => $employee->registered_phone];
                    }

                    return ['action' => 'hangup', 'call' => $lockedCall];
                }

                // Unknown/empty extension -> organization intake queue missed call
                if ($employee === null) {
                    $this->missedCall(
                        $lockedCall,
                        null,
                        null,
                        null,
                        CallStatus::Unanswered,
                        'Inbound caller did not enter a valid employee extension.',
                        $nowUtc,
                    );

                    return ['action' => 'unrouted', 'call' => $lockedCall->fresh()];
                }

                $matchedCrm = $lockedCall->counterparty_phone !== null
                    ? $this->customerMatcher->matchForEmployee($employee, $lockedCall->counterparty_phone)
                    : ['customer_id' => null, 'lead_id' => null];

                $isEligible = $employee->is_active
                    && $employee->password !== null
                    && $employee->branch_id !== null
                    && PhoneNormalizer::isValidE164($employee->registered_phone);
                $isAvailable = $employee->availability === Availability::Available;
                $isOccupied = $isEligible && $this->occupancy->isOccupied($employee->id);

                // Route to a live ringing only if eligible, available, and not busy/unresolved
                if ($isEligible && $isAvailable && ! $isOccupied) {
                    $lockedCall->forceFill([
                        'branch_id' => $employee->branch_id,
                        'employee_id' => $employee->id,
                        'customer_id' => $matchedCrm['customer_id'],
                        'lead_id' => $matchedCrm['lead_id'],
                        'status' => CallStatus::Connecting,
                        'dial_started_at' => $nowUtc,
                    ])->save();

                    return ['action' => 'dial', 'call' => $lockedCall->fresh(), 'employee_phone' => $employee->registered_phone];
                }

                // Available employee currently occupied -> log Busy and assign missed call to employee
                if ($isEligible && $isAvailable && $isOccupied) {
                    $this->missedCall(
                        $lockedCall,
                        $employee->branch_id,
                        $employee->id,
                        $matchedCrm,
                        CallStatus::Busy,
                        'Employee was busy on another call when inbound extension was dialed.',
                        $nowUtc,
                    );

                    return ['action' => 'unrouted', 'call' => $lockedCall->fresh()];
                }

                // Unavailable, disabled, or ineligible -> branch queue (or org queue when no branch)
                $this->missedCall(
                    $lockedCall,
                    $employee->branch_id,
                    null,
                    $matchedCrm,
                    CallStatus::Unanswered,
                    'Employee unavailable or ineligible for inbound routing.',
                    $nowUtc,
                );

                return ['action' => 'unrouted', 'call' => $lockedCall->fresh()];
            }, attempts: 3);
        });

        if (($outcome['action'] ?? null) === 'dial') {
            CallUpdated::dispatch($outcome['call']);
            InboundCallReceived::dispatch($outcome['call']);

            return $this->connectResponse((string) $outcome['employee_phone'], 200);
        }

        if (($outcome['call'] ?? null) !== null) {
            CallUpdated::dispatch($outcome['call']);
        }

        // Empty destination -> Exotel does not dial and the flow routes to the result Passthru.
        return $this->connectResponse(null, 200);
    }

    /**
     * Passthru endpoint after the Connect applet: records a connected conversation or a missed call.
     */
    public function result(Request $request): JsonResponse|Response
    {
        $callSid = trim($this->firstInput($request, ['CallSid']));
        $dialStatus = strtolower(trim($this->firstInput($request, ['DialCallStatus', 'Status'])));
        $dateUpdated = trim($this->firstInput($request, ['DateUpdated']));
        $conversationDuration = $this->resolveDuration($request);
        $callerPhone = PhoneNormalizer::normalize($this->firstInput($request, ['CallFrom', 'From']));

        if ($callSid === '') {
            return response()->json(['status' => 'ignored'], 200);
        }

        $uniqueKey = 'exotel_'.hash('sha256', implode('|', [
            'inbound-result',
            $callSid,
            $dialStatus,
            (string) ($conversationDuration ?? ''),
            $dateUpdated,
        ]));

        try {
            WebhookEvent::query()->create([
                'unique_key' => $uniqueKey,
                'provider' => 'exotel',
                'payload' => [
                    'CallSid' => $callSid,
                    'DialCallStatus' => $dialStatus,
                    'ConversationDuration' => $conversationDuration,
                    'DateUpdated' => $dateUpdated,
                ],
                'processed_at' => CarbonImmutable::now('UTC'),
            ]);
        } catch (QueryException) {
            return response()->json(['status' => 'duplicate'], 200);
        }

        $outcome = BranchScope::withoutBranchScope(function () use ($callSid, $dialStatus, $conversationDuration, $callerPhone): array {
            return DB::transaction(function () use ($callSid, $dialStatus, $conversationDuration, $callerPhone): array {
                $call = Call::query()->where('provider_inbound_call_uuid', $callSid)->first();

                if ($call === null) {
                    if ($callerPhone === null) {
                        return ['call' => null, 'updated' => false, 'disposition_triggered' => false];
                    }

                    $call = $this->findOrCreateInboundCall($callSid, $callerPhone);
                }

                User::query()->whereKey($call->employee_id)->lockForUpdate()->first();

                /** @var Call $lockedCall */
                $lockedCall = Call::query()->whereKey($call->id)->lockForUpdate()->firstOrFail();

                $nowUtc = CarbonImmutable::now('UTC');
                $wasDispositionRequired = (bool) $lockedCall->disposition_required;

                if ($this->isConnected($dialStatus, $conversationDuration, $lockedCall)) {
                    $lockedCall->forceFill([
                        'status' => CallStatus::Ended,
                        'answered_at' => $lockedCall->answered_at ?? $nowUtc,
                        'ended_at' => $lockedCall->ended_at ?? $nowUtc,
                        'b_leg_reconciled_at' => $lockedCall->b_leg_reconciled_at ?? $nowUtc,
                        'duration_seconds' => $conversationDuration ?? $lockedCall->duration_seconds,
                        'initiation_state' => CallInitiationState::Initiated,
                    ]);

                    if ($lockedCall->disposition_saved_at === null) {
                        $lockedCall->disposition_required = true;
                    }

                    $lockedCall->save();

                    $dispositionTriggered = ! $wasDispositionRequired
                        && $lockedCall->disposition_required
                        && $lockedCall->disposition_saved_at === null;

                    return ['call' => $lockedCall->fresh(), 'updated' => true, 'disposition_triggered' => $dispositionTriggered];
                }

                // Already finalized as missed by the Connect applet -> keep its status, just (re)assert task
                $terminalStatus = $this->terminalStatus($dialStatus, $lockedCall);

                $this->missedCall(
                    $lockedCall,
                    $lockedCall->branch_id,
                    $lockedCall->employee_id,
                    null,
                    $terminalStatus,
                    'Inbound caller was not connected to a representative.',
                    $nowUtc,
                    preserveCrm: true,
                );

                return ['call' => $lockedCall->fresh(), 'updated' => true, 'disposition_triggered' => false];
            }, attempts: 3);
        });

        if (($outcome['call'] ?? null) !== null && ($outcome['updated'] ?? false)) {
            CallUpdated::dispatch($outcome['call']);
        }

        if (($outcome['call'] ?? null) !== null && ($outcome['disposition_triggered'] ?? false)) {
            CallDispositionRequired::dispatch($outcome['call']);
        }

        return response()->json(['status' => 'ok'], 200);
    }

    /**
     * Finalizes an unrouted inbound call to a terminal status and creates its single missed-call
     * follow-up. When `$preserveCrm` is true, existing customer/lead links are retained.
     *
     * @param  array{customer_id: int|null, lead_id: int|null}|null  $matchedCrm
     */
    private function missedCall(
        Call $call,
        ?int $branchId,
        ?int $employeeId,
        ?array $matchedCrm,
        CallStatus $status,
        string $reason,
        CarbonImmutable $nowUtc,
        bool $preserveCrm = false,
    ): void {
        $customerId = $preserveCrm ? $call->customer_id : ($matchedCrm['customer_id'] ?? null);
        $leadId = $preserveCrm ? $call->lead_id : ($matchedCrm['lead_id'] ?? null);

        if (! $preserveCrm && $branchId === null) {
            $customerId = null;
            $leadId = null;
        }

        $call->forceFill([
            'branch_id' => $branchId,
            'employee_id' => $employeeId,
            'customer_id' => $customerId,
            'lead_id' => $leadId,
            'status' => $status,
            'ended_at' => $call->ended_at ?? $nowUtc,
            'b_leg_reconciled_at' => $call->b_leg_reconciled_at ?? $nowUtc,
            'disposition_required' => false,
            'initiation_state' => CallInitiationState::Initiated,
        ])->save();

        $this->missedCallCreator->execute($call->fresh(), $status, $reason);
    }

    /**
     * Resolves a specific employee from an entered extension, locking the row for routing.
     */
    private function resolveEmployeeByExtension(string $digits): ?User
    {
        $userId = User::query()->where('extension', $digits)->value('id');

        return $userId !== null
            ? User::query()->whereKey($userId)->lockForUpdate()->first()
            : null;
    }

    /**
     * Picks any available employee for a call that did not specify an extension: eligible,
     * marked available, not currently occupied, chosen round-robin by least-recently-assigned.
     * The chosen row is locked and re-checked so concurrent inbound calls never double-book.
     */
    private function selectAvailableEmployee(): ?User
    {
        $candidates = User::query()
            ->where('is_active', true)
            ->whereNotNull('password')
            ->whereNotNull('branch_id')
            ->whereNotNull('registered_phone')
            ->where('availability', Availability::Available->value)
            ->get()
            ->filter(fn (User $user): bool => PhoneNormalizer::isValidE164($user->registered_phone)
                && ! $this->occupancy->isOccupied($user->id));

        if ($candidates->isEmpty()) {
            return null;
        }

        $lastAssigned = Call::query()
            ->whereIn('employee_id', $candidates->pluck('id'))
            ->groupBy('employee_id')
            ->selectRaw('employee_id, MAX(created_at) as last_at')
            ->pluck('last_at', 'employee_id');

        /** @var User $chosen */
        $chosen = $candidates
            ->sortBy(fn (User $user): string => (string) ($lastAssigned[$user->id] ?? ''))
            ->first();

        $locked = User::query()->whereKey($chosen->id)->lockForUpdate()->first();

        if ($locked === null || $this->occupancy->isOccupied($locked->id)) {
            return null;
        }

        return $locked;
    }

    private function findOrCreateInboundCall(string $callSid, string $callerPhone): Call
    {
        $existing = Call::query()->where('provider_inbound_call_uuid', $callSid)->first();
        if ($existing !== null) {
            return $existing;
        }

        try {
            return Call::query()->create([
                'branch_id' => null,
                'employee_id' => null,
                'direction' => CallDirection::Inbound,
                'status' => CallStatus::Connecting,
                'provider_inbound_call_uuid' => $callSid,
                'customer_leg_uuid' => $callSid,
                'counterparty_phone' => $callerPhone,
                'initiation_state' => CallInitiationState::Initiated,
                'started_at' => CarbonImmutable::now('UTC'),
                'disposition_required' => false,
            ]);
        } catch (UniqueConstraintViolationException) {
            return Call::query()->where('provider_inbound_call_uuid', $callSid)->lockForUpdate()->firstOrFail();
        } catch (QueryException $e) {
            if ((string) ($e->errorInfo[0] ?? '') !== '23000') {
                throw $e;
            }

            return Call::query()->where('provider_inbound_call_uuid', $callSid)->lockForUpdate()->firstOrFail();
        }
    }

    private function isConnected(string $dialStatus, ?int $conversationDuration, Call $call): bool
    {
        if ($call->answered_at !== null) {
            return true;
        }

        return $dialStatus === 'completed' && ($conversationDuration === null || $conversationDuration >= 0);
    }

    private function terminalStatus(string $dialStatus, Call $call): CallStatus
    {
        // Preserve a status already determined by the Connect applet (busy/unanswered).
        if (in_array($call->status, [CallStatus::Busy, CallStatus::Unanswered, CallStatus::Failed], true)) {
            return $call->status;
        }

        return match ($dialStatus) {
            'busy' => CallStatus::Busy,
            'failed', 'canceled' => CallStatus::Failed,
            default => CallStatus::Unanswered,
        };
    }

    private function resolveDuration(Request $request): ?int
    {
        foreach (['DialCallDuration', 'ConversationDuration', 'Duration'] as $key) {
            $value = $request->input($key);
            if (is_numeric($value)) {
                return (int) $value;
            }
        }

        return null;
    }

    /**
     * @param  list<string>  $keys
     */
    private function firstInput(Request $request, array $keys): string
    {
        foreach ($keys as $key) {
            $value = $request->input($key, $request->query($key));
            if ($value !== null && $value !== '') {
                return (string) $value;
            }
        }

        return '';
    }

    /**
     * Builds the Programmable Connect applet JSON response. An empty `destination.numbers`
     * list tells Exotel not to dial, so the flow falls through to the result Passthru applet.
     */
    private function connectResponse(?string $employeePhone, int $status): JsonResponse
    {
        $callerId = trim((string) config('services.exotel.caller_id'));
        if ($callerId === '') {
            $callerId = trim((string) config('services.exotel.inbound_number'));
        }

        $recordEnabled = (bool) config('services.plivo.recording_enabled', false)
            && (bool) config('services.plivo.recording_consent_confirmed', false);

        return response()->json([
            'fetch_after_attempt' => false,
            'destination' => [
                'numbers' => $employeePhone !== null && $employeePhone !== '' ? [$employeePhone] : [],
            ],
            'outgoing_phone_number' => $callerId,
            'record' => $recordEnabled,
            'recording_channels' => 'dual',
            'max_ringing_duration' => 45,
            'max_conversation_duration' => 3600,
            'music_on_hold' => ['type' => 'operator_tone'],
        ], $status);
    }

    private function plain(string $body, int $status): Response
    {
        return response($body, $status, [
            'Content-Type' => 'text/plain; charset=utf-8',
        ]);
    }
}
