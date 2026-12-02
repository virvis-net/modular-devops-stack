<?php

namespace App\Services;

use Illuminate\Support\Facades\Log;

class HelloService
{
    public function handle(): array
    {
        Log::info('Demo API request handled', ['route' => 'api/hello']);

        return [
            'message' => 'Hello from Modular DevOps Stack API!',
        ];
    }
}
