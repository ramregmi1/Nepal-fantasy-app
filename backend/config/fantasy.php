<?php

return [
    // Draft Phase 4 checkpoint: the controller also requires the testing environment.
    'initial_squad_persistence' => false,
    // Local sandbox only; exact season must have both synthetic flags.
    'local_synthetic_squad_season_id' => env('NF_LOCAL_SQUAD_SEASON_ID'),
    // Phase 5 draft: test-only double entry, no scoring or publication.
    'match_event_entry' => false,
    // Test-only read-only scoring preview; requires the event-entry gate as well.
    'scoring_preview' => false,
];
