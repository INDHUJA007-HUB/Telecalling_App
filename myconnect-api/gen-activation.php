<?php

require __DIR__.'/vendor/autoload.php';
$app = require_once __DIR__.'/bootstrap/app.php';
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();

use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

$code = strtoupper(Str::random(8));
$u = App\Models\User::where('employee_code', 'EMP101')->first();
App\Models\ActivationCode::where('user_id', $u->id)->whereNull('used_at')->delete();
App\Models\ActivationCode::create([
    'user_id' => $u->id,
    'code_hash' => Hash::make($code),
    'expires_at' => now()->addHours(72),
    'used_at' => null,
]);

echo 'ACTIVATION_CODE='.$code.PHP_EOL;
