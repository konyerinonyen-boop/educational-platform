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

        $subject = $isVerification
            ? 'Your AXORA verification code'
            : 'Your AXORA password reset code';

        $message = $isVerification
            ? 'Use this code to verify your email address in AXORA.'
            : 'Use this code to reset your AXORA password.';

        $data = [
            'code' => $this->code,
            'message' => $message,
        ];

        return (new MailMessage)
            ->subject($subject)
            ->view([
                'emails.otp',
                'emails.otp-text',
            ], $data);
    }
}
