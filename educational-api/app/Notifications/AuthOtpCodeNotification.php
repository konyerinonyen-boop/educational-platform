<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class AuthOtpCodeNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct(
        private readonly string $code,
        private readonly string $purpose,
    ) {
        $this->onQueue('emails');
    }

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        $isVerification = $this->purpose === 'email_verification';

        $name = $notifiable->first_name
            ?: $notifiable->name
            ?: 'there';

        $copyCodeUrl = route('auth.otp.copy').'#code='.rawurlencode($this->code);

        return (new MailMessage)
            ->subject(
                $isVerification
                    ? 'Your AXORA verification code'
                    : 'Your AXORA password reset code'
            )
            ->view('emails.otp', [
                'name' => $name,
                'code' => $this->code,
                'copyCodeUrl' => $copyCodeUrl,
                'isVerification' => $isVerification,
            ]);
    }
}
