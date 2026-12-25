<?php

namespace App\Http\Controllers;

use App\Modules\Squads\InitialSquadService;
use App\Modules\Squads\LaterSquadService;
use App\Modules\Squads\PilotSquadRules;
use App\Modules\Squads\SquadValidator;
use App\Modules\Squads\TransferRules;
use Illuminate\Http\Request;

class SquadTransferController extends Controller
{
    public function preview(Request $request, LaterSquadService $service, SquadValidator $validator, PilotSquadRules $rules, TransferRules $transfers, InitialSquadService $store)
    {
        return response()->json(['data' => $service->transfer($request, false, $validator, $rules, $transfers, $store)]);
    }

    public function commit(Request $request, LaterSquadService $service, SquadValidator $validator, PilotSquadRules $rules, TransferRules $transfers, InitialSquadService $store)
    {
        return response()->json(['data' => $service->transfer($request, true, $validator, $rules, $transfers, $store)]);
    }

    public function captain(Request $request, LaterSquadService $service, InitialSquadService $store)
    {
        return response()->json(['data' => $service->captain($request, $store)]);
    }
}
