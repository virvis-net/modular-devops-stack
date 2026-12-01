<?php

namespace App\Http\Controllers;

use App\Http\Requests\HelloRequest;
use App\Http\Resources\HelloResource;
use App\Services\HelloService;

class HelloController
{
    public function __construct(protected HelloService $service)
    {
    }

    public function __invoke(HelloRequest $request)
    {
        $data = $this->service->handle();

        return new HelloResource($data);
    }
}
