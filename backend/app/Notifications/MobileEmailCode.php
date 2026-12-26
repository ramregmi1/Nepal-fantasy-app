<?php

namespace App\Notifications;

use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

final class MobileEmailCode extends Notification
{
    public function __construct(public readonly string $code, public readonly string $purpose) {}

    public function via(object $notifiable): array { return ['mail']; }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('Nepal Fantasy '.match ($this->purpose) {
                'register' => 'email verification',
                'link' => 'password setup',
                default => 'password reset',
            })
            ->line('Enter this one-time code in the Nepal Fantasy app: '.$this->code)
            ->line('This code expires in 10 minutes. Never share it with anyone.')
            ->line('If you did not request this, ignore this message.');
    }
}
