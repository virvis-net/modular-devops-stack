<?php

use App\Http\Middleware\RecordHttpMetrics;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Middleware;

$basePath = dirname(__FILE__, 2);

return Application::configure(basePath: $basePath)
    ->withRouting(
        web: $basePath.'/routes/web.php',
        api: $basePath.'/routes/api.php',
        commands: $basePath.'/routes/console.php',
        health: '/healthz',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->append(RecordHttpMetrics::class);
    })
    ->withExceptions()
    ->create();
