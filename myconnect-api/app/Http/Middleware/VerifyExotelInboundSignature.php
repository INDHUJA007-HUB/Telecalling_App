<?php

namespace App\Http\Middleware;

use App\Services\Telephony\ExotelWebhookUrlBuilder;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Verifies the static shared-secret token embedded in the Exotel App Bazaar inbound
 * call-flow URLs (Connect / Passthru applets). Exotel cannot sign per-call callbacks for
 * applet URLs, so the flow URL carries a deterministic HMAC token instead. `403` on failure.
 */
class VerifyExotelInboundSignature
{
    public function __construct(
        private readonly ExotelWebhookUrlBuilder $urlBuilder,
    ) {}

    public function handle(Request $request, Closure $next): Response
    {
        $providedToken = trim((string) $request->query('token', ''));

        if ($this->urlBuilder->verifyInboundToken($providedToken)) {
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
                'message' => 'Invalid Exotel inbound signature.',
                'details' => (object) [],
            ],
        ], 403);
    }
}
