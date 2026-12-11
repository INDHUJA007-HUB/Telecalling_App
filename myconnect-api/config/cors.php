<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Cross-Origin Resource Sharing (CORS) Configuration
    |--------------------------------------------------------------------------
    |
    | Allows the web admin app to call the JSON API from a browser origin.
    | Authentication is via Sanctum bearer tokens (not cookies), so
    | "supports_credentials" stays false and origins can be "*".
    | Restrict "allowed_origins" to the real admin domain before going public.
    |
    */

    'paths' => ['api/*', 'internal/*', 'broadcasting/auth'],

    'allowed_methods' => ['*'],

    'allowed_origins' => ['*'],

    'allowed_origins_patterns' => [],

    'allowed_headers' => ['*'],

    'exposed_headers' => [],

    'max_age' => 0,

    'supports_credentials' => false,

];
