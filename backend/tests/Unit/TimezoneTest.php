<?php

it('uses Kathmandu time for Nepal deadlines', function () {
    expect((new DateTimeImmutable('2027-01-01 12:15 UTC'))->setTimezone(new DateTimeZone('Asia/Kathmandu'))->format('H:i'))->toBe('18:00');
});
