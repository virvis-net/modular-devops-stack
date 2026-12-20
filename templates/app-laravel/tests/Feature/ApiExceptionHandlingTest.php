<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\Route;
use Tests\TestCase;

class ApiExceptionHandlingTest extends TestCase
{
    public function test_validation_failure_returns_422_json_with_message_and_errors(): void
    {
        Route::post('/api/test-validation', function () {
            $request = request();
            $request->validate(['email' => ['required', 'email']]);
        });

        $this->postJson('/api/test-validation', [])
            ->assertStatus(422)
            ->assertJsonStructure(['message', 'errors']);
    }

    public function test_missing_resource_returns_404_json_with_message(): void
    {
        $this->getJson('/api/does-not-exist')
            ->assertStatus(404)
            ->assertJsonStructure(['message']);
    }

    public function test_unexpected_exception_returns_500_json_with_message(): void
    {
        Route::get('/api/test-exception', function () {
            throw new \RuntimeException('Something went wrong');
        });

        $this->getJson('/api/test-exception')
            ->assertStatus(500)
            ->assertJsonStructure(['message']);
    }
}
