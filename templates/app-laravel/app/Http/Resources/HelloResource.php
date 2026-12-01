<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class HelloResource extends JsonResource
{
    public static $wrap = false;

    public function toArray(Request $request): array
    {
        return $this->resource;
    }
}
