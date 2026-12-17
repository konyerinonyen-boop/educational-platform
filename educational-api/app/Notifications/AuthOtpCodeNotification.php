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
        $action = $isVerification ? 'verify your email address' : 'reset your password';

        return (new MailMessage)
            ->subject($isVerification ? 'Your AXORA email verification code' : 'Your AXORA password reset code')
            ->greeting('Hello '.($notifiable->first_name ?: $notifiable->name ?: 'there').',')
            ->line('Use the six-digit code below to '.$action.'.')
            ->line('**'.$this->code.'**')
            ->line('This code expires in 10 minutes and can only be used once.')
            ->line('If you did not request this, you can safely ignore this email.')
            ->salutation('Regards, AXORA');
    }
}
