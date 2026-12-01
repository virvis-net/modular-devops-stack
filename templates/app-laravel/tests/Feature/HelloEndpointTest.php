<?php

namespace Tests\Feature;

use Tests\TestCase;

class HelloEndpointTest extends TestCase
{
    public function test_hello_endpoint_returns_expected_response(): void
    {
        $this->getJson('/api/hello')
            ->assertOk()
            ->assertExactJson([
                'message' => 'Hello from Modular DevOps Stack API!',
            ]);
    }
}
