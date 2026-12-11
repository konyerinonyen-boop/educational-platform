<?php

namespace App\Notifications;

use Illuminate\Auth\Notifications\VerifyEmail;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;

class QueuedVerifyEmail extends VerifyEmail implements ShouldQueue
{
    use Queueable;

    public function toMail($notifiable): MailMessage
    {
        $expiresIn = (int) config('auth.verification.expire', 60);

        return (new MailMessage)
            ->subject('Verify your email address')
            ->view('emails.auth.verify-email', [
                'userName' => $notifiable->first_name
                    ?: ($notifiable->name ?: 'there'),
                'actionUrl' => $this->verificationUrl($notifiable),
                'expiresIn' => $expiresIn,
            ]);
    }
}
