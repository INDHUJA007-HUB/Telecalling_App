<?php

namespace App\Services\Telephony;

use App\Contracts\PlivoClient;
use App\Exceptions\PlivoAmbiguousFailureException;
use App\Exceptions\PlivoDefinitiveFailureException;
use App\Models\Call;
use GuzzleHttp\Client as GuzzleClient;
use GuzzleHttp\Exception\TransferException;
use Illuminate\Support\Facades\Log;

/**
 * Production Exotel v1 Connect REST API adapter (`Calls/connect.json`).
 *
 * Calls the employee's registered phone first (`From`), then bridges the customer
 * (`To`) using the central ExoPhone (`CallerId`). Executes at most once per
 * StartPlivoCall job without automatic retries on HTTP 5xx/timeouts.
 */
class LiveExotelClient implements PlivoClient
{
    public function __construct(
        private readonly ExotelWebhookUrlBuilder $urlBuilder,
        private readonly ?GuzzleClient $guzzleClientOverride = null,
    ) {}

    public function initiateOutboundCall(Call $call, string $employeePhone, string $customerPhone): ?string
    {
        if (config('services.telephony.provider') !== 'exotel' || ! (bool) config('services.exotel.live_enabled', false)) {
            return null;
        }

        [$accountSid, $apiKey, $apiToken, $subdomain, $callerId] = $this->requireLiveCredentials();

        $from = trim($employeePhone);
        $to = trim($customerPhone);
        if ($from === '' || $to === '' || $from === $to) {
            throw new PlivoDefinitiveFailureException(
                'Invalid Exotel employee or customer phone number.',
                'invalid_call_parties',
            );
        }

        $endpoint = "https://{$subdomain}/v1/Accounts/{$accountSid}/Calls/connect.json";
        $recordEnabled = (bool) config('services.plivo.recording_enabled', false)
            && (bool) config('services.plivo.recording_consent_confirmed', false);

        $formParams = [
            'From' => $from,
            'To' => $to,
            'CallerId' => $callerId,
            'CallType' => 'trans',
            'CustomField' => (string) $call->id,
            'Record' => $recordEnabled ? 'true' : 'false',
        ];

        $statusCallbackUrl = $this->urlBuilder->statusCallbackUrl($call);
        if ($statusCallbackUrl !== '') {
            $formParams['StatusCallback'] = $statusCallbackUrl;
            $formParams['StatusCallbackContentType'] = 'application/json';
            $formParams['StatusCallbackEvents[0]'] = 'answered';
            $formParams['StatusCallbackEvents[1]'] = 'terminal';
        }

        $client = $this->guzzleClientOverride ?? new GuzzleClient([
            'connect_timeout' => max(1, (int) config('services.exotel.connect_timeout', 5)),
            'timeout' => max(2, (int) config('services.exotel.request_timeout', 15)),
            'http_errors' => false,
            'allow_redirects' => false,
        ]);

        try {
            $response = $client->request('POST', $endpoint, [
                'auth' => [$apiKey, $apiToken],
                'headers' => ['Accept' => 'application/json'],
                'form_params' => $formParams,
            ]);
        } catch (TransferException) {
            Log::error('Exotel call initiation network or timeout failure', [
                'call_id' => $call->id,
                'error_code' => 'exotel_network_or_timeout',
            ]);

            throw new PlivoAmbiguousFailureException(
                'Exotel request failed due to network error or timeout.',
                'exotel_network_or_timeout',
            );
        } catch (\Throwable $e) {
            Log::error('Unexpected Exotel call initiation failure', [
                'call_id' => $call->id,
                'exception_class' => $e::class,
            ]);

            throw new PlivoAmbiguousFailureException(
                'Unexpected error during Exotel outbound call initiation.',
                'exotel_unexpected_error',
            );
        }

        $statusCode = $response->getStatusCode();
        $decoded = json_decode((string) $response->getBody(), true);

        if ($statusCode >= 400 && $statusCode < 500 && $statusCode !== 429) {
            Log::warning('Exotel call initiation rejected by provider', [
                'call_id' => $call->id,
                'http_status' => $statusCode,
            ]);

            throw new PlivoDefinitiveFailureException(
                "Exotel rejected outbound call initiation with HTTP {$statusCode}.",
                "exotel_http_{$statusCode}",
            );
        }

        if ($statusCode < 200 || $statusCode >= 300) {
            Log::error('Exotel call initiation received ambiguous HTTP response', [
                'call_id' => $call->id,
                'http_status' => $statusCode,
            ]);

            throw new PlivoAmbiguousFailureException(
                "Exotel returned transient/ambiguous HTTP {$statusCode}.",
                "exotel_http_{$statusCode}",
            );
        }

        $callSid = is_array($decoded) ? trim((string) ($decoded['Call']['Sid'] ?? '')) : '';
        if ($callSid === '') {
            Log::error('Exotel call initiation response lacked Call.Sid', [
                'call_id' => $call->id,
            ]);

            throw new PlivoAmbiguousFailureException(
                'Exotel response did not include Call.Sid.',
                'exotel_missing_call_sid',
            );
        }

        return $callSid;
    }

    /**
     * @return array{0: string, 1: string, 2: string, 3: string, 4: string}
     */
    private function requireLiveCredentials(): array
    {
        $accountSid = trim((string) config('services.exotel.account_sid'));
        $apiKey = trim((string) config('services.exotel.api_key'));
        $apiToken = trim((string) config('services.exotel.api_token'));
        $subdomain = trim((string) config('services.exotel.subdomain', 'api.exotel.com'));
        $callerId = trim((string) config('services.exotel.caller_id'));

        if ($callerId === '') {
            $testNumbers = explode(',', (string) config('services.exotel.test_numbers', ''));
            $callerId = trim($testNumbers[0] ?? '');
        }

        if ($accountSid === '' || $apiKey === '' || $apiToken === '' || $subdomain === '' || $callerId === '') {
            throw new PlivoDefinitiveFailureException(
                'Incomplete Exotel live configuration.',
                'incomplete_exotel_configuration',
            );
        }

        return [$accountSid, $apiKey, $apiToken, $subdomain, $callerId];
    }
}
