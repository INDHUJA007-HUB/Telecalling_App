<?php

namespace App\Services\Telephony;

use App\Models\Call;

/**
 * Builds and verifies HMAC-authenticated Exotel StatusCallback URLs.
 */
class ExotelWebhookUrlBuilder
{
    public function statusCallbackUrl(Call $call): string
    {
        $base = rtrim(trim((string) (config('services.telephony.webhook_base_url') ?: config('app.url'))), '/');
        if ($base === '' || ! str_starts_with(strtolower($base), 'https://')) {
            return '';
        }

        $token = $this->signatureForCall($call->id);
        $query = http_build_query([
            'call_id' => $call->id,
            'token' => $token,
        ]);

        return "{$base}/webhooks/exotel/status?{$query}";
    }

    public function verifyToken(int|string $callId, string $providedToken): bool
    {
        if ($providedToken === '') {
            return false;
        }

        $expected = $this->signatureForCall($callId);

        return $expected !== '' && hash_equals($expected, $providedToken);
    }

    /**
     * Connect-applet URL for the inbound call flow. Exotel calls it to obtain the
     * employee phone number that should be dialed after the caller enters an extension.
     */
    public function inboundConnectUrl(): string
    {
        return $this->inboundUrl('connect');
    }

    /**
     * Passthru-applet URL for the inbound call flow. Exotel calls it after the Connect
     * applet resolves (agent answered or not) so the outcome can be recorded.
     */
    public function inboundResultUrl(): string
    {
        return $this->inboundUrl('result');
    }

    public function verifyInboundToken(string $providedToken): bool
    {
        $expected = $this->signatureForChannel('exotel-inbound');

        return $expected !== '' && $providedToken !== '' && hash_equals($expected, $providedToken);
    }

    private function inboundUrl(string $path): string
    {
        $base = rtrim(trim((string) (config('services.telephony.webhook_base_url') ?: config('app.url'))), '/');
        if ($base === '' || ! str_starts_with(strtolower($base), 'https://')) {
            return '';
        }

        $query = http_build_query(['token' => $this->signatureForChannel('exotel-inbound')]);

        return "{$base}/webhooks/exotel/inbound/{$path}?{$query}";
    }

    private function signatureForCall(int|string $callId): string
    {
        return $this->signatureForChannel((string) $callId);
    }

    private function signatureForChannel(string $channel): string
    {
        $secret = trim((string) (config('services.telephony.webhook_secret') ?: config('services.exotel.api_token')));
        if ($secret === '') {
            return '';
        }

        return hash_hmac('sha256', $channel, $secret);
    }
}
