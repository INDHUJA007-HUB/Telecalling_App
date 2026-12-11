<?php

use App\Enums\CallDirection;
use App\Enums\CallInitiationState;
use App\Enums\CallStatus;
use App\Exceptions\PlivoAmbiguousFailureException;
use App\Exceptions\PlivoDefinitiveFailureException;
use App\Models\Branch;
use App\Models\Call;
use App\Models\Customer;
use App\Models\User;
use App\Models\WebhookEvent;
use App\Services\Telephony\ExotelWebhookUrlBuilder;
use App\Services\Telephony\LiveExotelClient;
use GuzzleHttp\Client as GuzzleClient;
use GuzzleHttp\Handler\MockHandler;
use GuzzleHttp\HandlerStack;
use GuzzleHttp\Middleware;
use GuzzleHttp\Psr7\Response;
use Illuminate\Foundation\Testing\RefreshDatabase;

uses(RefreshDatabase::class);

it('initiates an Exotel Connect call with employee-first parties and returns Call.Sid', function () {
    config([
        'services.telephony.provider' => 'exotel',
        'services.telephony.webhook_base_url' => 'https://api.myconnect.test',
        'services.telephony.webhook_secret' => 'exotel-webhook-secret-test',
        'services.exotel.live_enabled' => true,
        'services.exotel.account_sid' => 'acct_test',
        'services.exotel.api_key' => 'key_test',
        'services.exotel.api_token' => 'token_test',
        'services.exotel.subdomain' => 'api.exotel.com',
        'services.exotel.caller_id' => '08047000001',
    ]);

    $branch = Branch::factory()->create();
    $emp = User::factory()->employee()->create(['branch_id' => $branch->id]);
    $customer = Customer::factory()->create(['branch_id' => $branch->id]);
    $call = Call::factory()->create([
        'branch_id' => $branch->id,
        'employee_id' => $emp->id,
        'customer_id' => $customer->id,
        'direction' => CallDirection::Outbound,
        'status' => CallStatus::Reserved,
        'initiation_state' => CallInitiationState::Claiming,
    ]);

    $history = [];
    $mock = new MockHandler([
        new Response(200, ['Content-Type' => 'application/json'], json_encode([
            'Call' => ['Sid' => 'exotel-sid-9001', 'Status' => 'in-progress'],
        ], JSON_THROW_ON_ERROR)),
    ]);
    $stack = HandlerStack::create($mock);
    $stack->push(Middleware::history($history));
    $guzzle = new GuzzleClient(['handler' => $stack, 'http_errors' => false]);

    $client = new LiveExotelClient(app(ExotelWebhookUrlBuilder::class), $guzzle);
    $sid = $client->initiateOutboundCall($call, '+919800000001', '+919800000002');

    expect($sid)->toBe('exotel-sid-9001')
        ->and($history)->toHaveCount(1);

    parse_str((string) $history[0]['request']->getBody(), $params);
    expect((string) $history[0]['request']->getUri())
        ->toBe('https://api.exotel.com/v1/Accounts/acct_test/Calls/connect.json')
        ->and($params['From'])->toBe('+919800000001')
        ->and($params['To'])->toBe('+919800000002')
        ->and($params['CallerId'])->toBe('08047000001')
        ->and($params['CallType'])->toBe('trans')
        ->and($params['CustomField'])->toBe((string) $call->id)
        ->and($params['StatusCallback'])->toContain('/webhooks/exotel/status');
});

it('maps Exotel 4xx to definitive failure and 5xx to ambiguous failure', function () {
    config([
        'services.telephony.provider' => 'exotel',
        'services.exotel.live_enabled' => true,
        'services.exotel.account_sid' => 'acct_test',
        'services.exotel.api_key' => 'key_test',
        'services.exotel.api_token' => 'token_test',
        'services.exotel.subdomain' => 'api.exotel.com',
        'services.exotel.caller_id' => '08047000001',
    ]);

    $branch = Branch::factory()->create();
    $emp = User::factory()->employee()->create(['branch_id' => $branch->id]);
    $call = Call::factory()->create([
        'branch_id' => $branch->id,
        'employee_id' => $emp->id,
        'status' => CallStatus::Reserved,
    ]);

    $client400 = new LiveExotelClient(
        app(ExotelWebhookUrlBuilder::class),
        new GuzzleClient([
            'handler' => HandlerStack::create(new MockHandler([new Response(400, [], '{}')])),
            'http_errors' => false,
        ]),
    );
    expect(fn () => $client400->initiateOutboundCall($call, '+919800000001', '+919800000002'))
        ->toThrow(PlivoDefinitiveFailureException::class);

    $client500 = new LiveExotelClient(
        app(ExotelWebhookUrlBuilder::class),
        new GuzzleClient([
            'handler' => HandlerStack::create(new MockHandler([new Response(500, [], '{}')])),
            'http_errors' => false,
        ]),
    );
    expect(fn () => $client500->initiateOutboundCall($call, '+919800000001', '+919800000002'))
        ->toThrow(PlivoAmbiguousFailureException::class);
});

it('rejects unsigned Exotel webhooks, transitions answered/completed calls idempotently, and handles busy without disposition', function () {
    config([
        'services.telephony.provider' => 'exotel',
        'services.telephony.webhook_base_url' => 'https://api.myconnect.test',
        'services.telephony.webhook_secret' => 'exotel-webhook-secret-test',
    ]);

    $branch = Branch::factory()->create();
    $emp = User::factory()->employee()->create(['branch_id' => $branch->id]);
    $call = Call::factory()->create([
        'branch_id' => $branch->id,
        'employee_id' => $emp->id,
        'direction' => CallDirection::Outbound,
        'status' => CallStatus::Connecting,
        'provider_request_uuid' => 'exo-sid-1',
        'disposition_required' => false,
    ]);

    // Unsigned request rejected -> 403
    $this->postJson("/webhooks/exotel/status?call_id={$call->id}&token=bad", [
        'CallSid' => 'exo-sid-1',
        'Status' => 'completed',
    ])->assertStatus(403);

    $signedUrl = app(ExotelWebhookUrlBuilder::class)->statusCallbackUrl($call);

    // 1. Answered callback -> status = answered
    $this->postJson($signedUrl, [
        'CallSid' => 'exo-sid-1',
        'EventType' => 'answered',
        'Status' => 'in-progress',
        'DateUpdated' => '2026-12-10 22:50:00',
    ])->assertOk();

    expect($call->fresh()->status)->toBe(CallStatus::Answered);

    // 2. Terminal completed callback -> status = ended, disposition_required = true
    $terminalPayload = [
        'CallSid' => 'exo-sid-1',
        'EventType' => 'terminal',
        'Status' => 'completed',
        'ConversationDuration' => 45,
        'DateUpdated' => '2026-12-10 22:51:00',
    ];
    $this->postJson($signedUrl, $terminalPayload)->assertOk();

    $fresh = $call->fresh();
    expect($fresh->status)->toBe(CallStatus::Ended)
        ->and($fresh->disposition_required)->toBeTrue()
        ->and($fresh->duration_seconds)->toBe(45);

    // 3. Duplicate replay returns 200 duplicate without re-processing
    $this->postJson($signedUrl, $terminalPayload)
        ->assertOk()
        ->assertJson(['status' => 'duplicate']);
    expect(WebhookEvent::query()->where('provider', 'exotel')->count())->toBe(2);

    // 4. Busy call ends without disposition_required
    $busyCall = Call::factory()->create([
        'branch_id' => $branch->id,
        'employee_id' => $emp->id,
        'direction' => CallDirection::Outbound,
        'status' => CallStatus::Connecting,
        'provider_request_uuid' => 'exo-sid-busy',
    ]);
    $busyUrl = app(ExotelWebhookUrlBuilder::class)->statusCallbackUrl($busyCall);
    $this->postJson($busyUrl, [
        'CallSid' => 'exo-sid-busy',
        'EventType' => 'terminal',
        'Status' => 'busy',
        'ConversationDuration' => 0,
        'DateUpdated' => '2026-12-10 22:52:00',
    ])->assertOk();

    expect($busyCall->fresh()->status)->toBe(CallStatus::Busy)
        ->and($busyCall->fresh()->disposition_required)->toBeFalse();
});
