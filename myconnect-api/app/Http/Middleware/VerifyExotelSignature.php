<?php

namespace App\Http\Middleware;

use App\Services\Telephony\ExotelWebhookUrlBuilder;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Verifies HMAC-signed Exotel StatusCallback requests (`403` on failure).
 */
class VerifyExotelSignature
{
    public function __construct(
        private readonly ExotelWebhookUrlBuilder $urlBuilder,
    ) {}

    public function handle(Request $request, Closure $next): Response
    {
        $callId = trim((string) ($request->query('call_id') ?: $request->input('CustomField', '')));
        $providedToken = trim((string) $request->query('token', ''));

        if ($callId !== '' && $this->urlBuilder->verifyToken($callId, $providedToken)) {
            return $next($request);
        }

        $configuredSecret = trim((string) config('services.telephony.webhook_secret', ''));
        $headerSecret = trim((string) $request->header('X-Exotel-Webhook-Secret', ''));
        if ($configuredSecret !== '' && $headerSecret !== '' && hash_equals($configuredSecret, $headerSecret)) {
            return $next($request);
        }

        return response()->json([
            'error' => [
                'code' => 'FORBIDDEN',
                'message' => 'Invalid Exotel webhook signature.',
                'details' => (object) [],
            ],
        ], 403);
    }
}
