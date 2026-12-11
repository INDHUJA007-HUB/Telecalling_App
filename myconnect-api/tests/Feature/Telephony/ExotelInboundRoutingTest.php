<?php

use App\Enums\Availability;
use App\Enums\CallDirection;
use App\Enums\CallStatus;
use App\Enums\FollowUpQueue;
use App\Enums\FollowUpReason;
use App\Events\CallUpdated;
use App\Events\InboundCallReceived;
use App\Events\MissedCallCreated;
use App\Models\Branch;
use App\Models\Call;
use App\Models\FollowUp;
use App\Models\User;
use App\Services\Telephony\ExotelWebhookUrlBuilder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Event;

uses(RefreshDatabase::class);

function exotelInboundPath(string $action): string
{
    $builder = app(ExotelWebhookUrlBuilder::class);
    $url = $action === 'connect' ? $builder->inboundConnectUrl() : $builder->inboundResultUrl();
    $parts = parse_url($url);

    return $parts['path'].'?'.$parts['query'];
}

beforeEach(function () {
    config([
        'services.telephony.provider' => 'exotel',
        'services.telephony.webhook_base_url' => 'https://api.myconnect.test',
        'services.telephony.webhook_secret' => 'exotel-webhook-secret-test',
        'services.exotel.inbound_number' => '+918099990000',
    ]);
});

it('rejects unsigned inbound flow requests and routes the caller to an available employee', function () {
    Event::fake([CallUpdated::class, InboundCallReceived::class]);

    $branch = Branch::factory()->create();
    $emp = User::factory()->employee()->create([
        'branch_id' => $branch->id,
        'extension' => '101',
        'registered_phone' => '+919000000101',
        'availability' => Availability::Available,
    ]);

    $params = [
        'CallSid' => 'exo-inb-1',
        'CallFrom' => '+919876543210',
        'CallTo' => '+918099990000',
        'digits' => '101',
    ];

    // Missing token -> 403, nothing created
    $this->post('/webhooks/exotel/inbound/connect', $params)->assertStatus(403);
    expect(Call::withoutGlobalScopes()->count())->toBe(0);

    // Wrong inbound number -> 403
    $this->post(exotelInboundPath('connect'), array_merge($params, ['CallTo' => '+918000000001']))
        ->assertStatus(403);

    // Valid -> returns the employee number as the Connect applet destination, call routed
    $res = $this->post(exotelInboundPath('connect'), $params);
    $res->assertOk();
    expect($res->json('destination.numbers'))->toBe(['+919000000101'])
        ->and($res->headers->get('Content-Type'))->toContain('application/json');

    $call = Call::withoutGlobalScopes()->firstOrFail();
    expect($call->direction)->toBe(CallDirection::Inbound)
        ->and($call->status)->toBe(CallStatus::Connecting)
        ->and($call->branch_id)->toBe($branch->id)
        ->and($call->employee_id)->toBe($emp->id)
        ->and($call->provider_inbound_call_uuid)->toBe('exo-inb-1')
        ->and($call->counterparty_phone)->toBe('+919876543210')
        ->and($call->answered_at)->toBeNull()
        ->and($call->disposition_required)->toBeFalse();

    Event::assertDispatched(InboundCallReceived::class, 1);

    // Duplicate connect returns the same number and does not duplicate the call
    $dup = $this->post(exotelInboundPath('connect'), $params)->assertOk();
    expect($dup->json('destination.numbers'))->toBe(['+919000000101'])
        ->and(Call::withoutGlobalScopes()->count())->toBe(1);

    // Result: connected conversation -> ended with disposition required
    $this->post(exotelInboundPath('result'), [
        'CallSid' => 'exo-inb-1',
        'DialCallStatus' => 'completed',
        'ConversationDuration' => 42,
        'CallFrom' => '+919876543210',
    ])->assertOk();

    $fresh = $call->fresh();
    expect($fresh->status)->toBe(CallStatus::Ended)
        ->and($fresh->disposition_required)->toBeTrue()
        ->and($fresh->duration_seconds)->toBe(42);
});

it('creates exactly one organization-queue callback for an unknown extension and supports idempotent replay', function () {
    Event::fake([MissedCallCreated::class, CallUpdated::class]);

    $res = $this->post(exotelInboundPath('connect'), [
        'CallSid' => 'exo-inb-unknown',
        'CallFrom' => '+919812345678',
        'CallTo' => '+918099990000',
        'digits' => '999',
    ])->assertOk();

    expect($res->json('destination.numbers'))->toBe([]);

    $call = Call::withoutGlobalScopes()->where('provider_inbound_call_uuid', 'exo-inb-unknown')->firstOrFail();
    expect($call->status)->toBe(CallStatus::Unanswered)
        ->and($call->branch_id)->toBeNull()
        ->and($call->employee_id)->toBeNull();

    $fu = FollowUp::withoutGlobalScopes()->where('source_call_id', $call->id)->firstOrFail();
    expect($fu->branch_id)->toBeNull()
        ->and($fu->assigned_to)->toBeNull()
        ->and($fu->queue)->toBe(FollowUpQueue::Organization)
        ->and($fu->reason)->toBe(FollowUpReason::MissedCall)
        ->and($fu->callback_phone)->toBe('+919812345678');

    // Replaying the result Passthru must not create a second callback task
    $this->post(exotelInboundPath('result'), [
        'CallSid' => 'exo-inb-unknown',
        'DialCallStatus' => 'no-answer',
        'CallFrom' => '+919812345678',
    ])->assertOk();

    expect(FollowUp::withoutGlobalScopes()->where('source_call_id', $call->id)->count())->toBe(1);
});

it('routes unavailable and occupied employees to branch/employee queues without dialing', function () {
    $branch = Branch::factory()->create();

    // Unavailable employee -> branch queue
    $unavail = User::factory()->employee()->create([
        'branch_id' => $branch->id,
        'extension' => '102',
        'availability' => Availability::Unavailable,
    ]);

    $this->post(exotelInboundPath('connect'), [
        'CallSid' => 'exo-inb-unavail',
        'CallFrom' => '+919822223333',
        'CallTo' => '+918099990000',
        'digits' => '102',
    ])->assertOk();

    $call1 = Call::withoutGlobalScopes()->where('provider_inbound_call_uuid', 'exo-inb-unavail')->firstOrFail();
    expect($call1->status)->toBe(CallStatus::Unanswered)
        ->and($call1->branch_id)->toBe($branch->id)
        ->and($call1->employee_id)->toBeNull();

    $fu1 = FollowUp::withoutGlobalScopes()->where('source_call_id', $call1->id)->firstOrFail();
    expect($fu1->queue)->toBe(FollowUpQueue::Branch)
        ->and($fu1->assigned_to)->toBeNull();

    // Occupied employee -> busy, callback assigned to that employee
    $busy = User::factory()->employee()->create([
        'branch_id' => $branch->id,
        'extension' => '105',
        'registered_phone' => '+919000000105',
        'availability' => Availability::Available,
    ]);
    Call::factory()->create([
        'branch_id' => $branch->id,
        'employee_id' => $busy->id,
        'status' => CallStatus::Answered,
    ]);

    $this->post(exotelInboundPath('connect'), [
        'CallSid' => 'exo-inb-busy',
        'CallFrom' => '+919822226666',
        'CallTo' => '+918099990000',
        'digits' => '105',
    ])->assertOk();

    $call2 = Call::withoutGlobalScopes()->where('provider_inbound_call_uuid', 'exo-inb-busy')->firstOrFail();
    expect($call2->status)->toBe(CallStatus::Busy)
        ->and($call2->employee_id)->toBe($busy->id);

    $fu2 = FollowUp::withoutGlobalScopes()->where('source_call_id', $call2->id)->firstOrFail();
    expect($fu2->assigned_to)->toBe($busy->id)
        ->and($fu2->queue)->toBeNull();
});

it('records a missed callback when the routed employee does not answer', function () {
    $branch = Branch::factory()->create();
    $emp = User::factory()->employee()->create([
        'branch_id' => $branch->id,
        'extension' => '201',
        'registered_phone' => '+919000000201',
        'availability' => Availability::Available,
    ]);

    $this->post(exotelInboundPath('connect'), [
        'CallSid' => 'exo-inb-noanswer',
        'CallFrom' => '+919833334444',
        'CallTo' => '+918099990000',
        'digits' => '201',
    ])->assertOk();

    $call = Call::withoutGlobalScopes()->where('provider_inbound_call_uuid', 'exo-inb-noanswer')->firstOrFail();
    expect($call->employee_id)->toBe($emp->id);

    $this->post(exotelInboundPath('result'), [
        'CallSid' => 'exo-inb-noanswer',
        'DialCallStatus' => 'no-answer',
        'CallFrom' => '+919833334444',
    ])->assertOk();

    $fresh = $call->fresh();
    expect($fresh->status)->toBe(CallStatus::Unanswered)
        ->and($fresh->disposition_required)->toBeFalse();

    $fu = FollowUp::withoutGlobalScopes()->where('source_call_id', $call->id)->firstOrFail();
    expect($fu->assigned_to)->toBe($emp->id)
        ->and($fu->queue)->toBeNull()
        ->and($fu->callback_phone)->toBe('+919833334444');
});

it('rings any available employee when no extension is entered', function () {
    $branch = Branch::factory()->create();
    User::factory()->employee()->create([
        'branch_id' => $branch->id,
        'extension' => '301',
        'registered_phone' => '+919000000301',
        'availability' => Availability::Available,
    ]);
    User::factory()->employee()->create([
        'branch_id' => $branch->id,
        'extension' => '302',
        'registered_phone' => '+919000000302',
        'availability' => Availability::Available,
    ]);

    $res = $this->post(exotelInboundPath('connect'), [
        'CallSid' => 'exo-any-1',
        'CallFrom' => '+919800000001',
        'CallTo' => '+918099990000',
    ])->assertOk();

    $dialed = $res->json('destination.numbers.0');
    expect($dialed)->toBeIn(['+919000000301', '+919000000302']);

    $call = Call::withoutGlobalScopes()->where('provider_inbound_call_uuid', 'exo-any-1')->firstOrFail();
    $dialedEmployee = User::query()->where('registered_phone', $dialed)->firstOrFail();

    expect($call->status)->toBe(CallStatus::Connecting)
        ->and($call->branch_id)->toBe($branch->id)
        ->and($call->employee_id)->toBe($dialedEmployee->id);
});

it('distributes consecutive inbound calls across available employees', function () {
    $branch = Branch::factory()->create();
    foreach (['401' => '+919000000401', '402' => '+919000000402'] as $ext => $phone) {
        User::factory()->employee()->create([
            'branch_id' => $branch->id,
            'extension' => (string) $ext,
            'registered_phone' => $phone,
            'availability' => Availability::Available,
        ]);
    }

    $first = $this->post(exotelInboundPath('connect'), [
        'CallSid' => 'exo-rr-1',
        'CallFrom' => '+919800000010',
        'CallTo' => '+918099990000',
    ])->assertOk()->json('destination.numbers.0');

    $second = $this->post(exotelInboundPath('connect'), [
        'CallSid' => 'exo-rr-2',
        'CallFrom' => '+919800000011',
        'CallTo' => '+918099990000',
    ])->assertOk()->json('destination.numbers.0');

    expect($first)->not->toBe($second)
        ->and(collect([$first, $second])->sort()->values()->all())
        ->toBe(['+919000000401', '+919000000402']);
});

it('logs an organization-queue callback when no employee is available', function () {
    $branch = Branch::factory()->create();
    User::factory()->employee()->create([
        'branch_id' => $branch->id,
        'extension' => '501',
        'registered_phone' => '+919000000501',
        'availability' => Availability::Unavailable,
    ]);

    $res = $this->post(exotelInboundPath('connect'), [
        'CallSid' => 'exo-any-none',
        'CallFrom' => '+919800000020',
        'CallTo' => '+918099990000',
    ])->assertOk();

    expect($res->json('destination.numbers'))->toBe([]);

    $call = Call::withoutGlobalScopes()->where('provider_inbound_call_uuid', 'exo-any-none')->firstOrFail();
    expect($call->status)->toBe(CallStatus::Unanswered)
        ->and($call->employee_id)->toBeNull();

    $fu = FollowUp::withoutGlobalScopes()->where('source_call_id', $call->id)->firstOrFail();
    expect($fu->queue)->toBe(FollowUpQueue::Organization)
        ->and($fu->callback_phone)->toBe('+919800000020');
});
