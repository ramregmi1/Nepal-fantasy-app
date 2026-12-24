<?php

it('serves the sign-in page without exposing Google secrets', function () {
    config(['services.google.client_secret' => 'private-example', 'services.google.client_id' => null]);
    $this->withoutVite()->get('/')->assertOk()->assertDontSee('private-example');
    $this->get('/auth/google')->assertStatus(503);
});
