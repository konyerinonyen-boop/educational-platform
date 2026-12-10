<?php

namespace App\Http\Responses\Api\V1;

use Illuminate\Http\Response;

class EmailVerificationResultResponse
{
    public static function success(?string $continueUrl = null): Response
    {
        return self::render(
            success: true,
            heading: 'Email verified',
            message: 'Your email address has been verified successfully. You can now sign in and continue setting up your account.',
            continueUrl: $continueUrl,
        );
    }

    public static function alreadyVerified(?string $continueUrl = null): Response
    {
        return self::render(
            success: true,
            heading: 'Email already verified',
            message: 'This email address has already been verified. No further action is needed — you can sign in right away.',
            continueUrl: $continueUrl,
        );
    }

    public static function failure(string $message): Response
    {
        return self::render(
            success: false,
            heading: 'Verification failed',
            message: $message,
            continueUrl: null,
            statusCode: 403,
        );
    }

    private static function render(
        bool $success,
        string $heading,
        string $message,
        ?string $continueUrl,
        int $statusCode = 200,
    ): Response {
        return response()->view('auth.verification-result', [
            'success' => $success,
            'heading' => $heading,
            'message' => $message,
            'continueUrl' => $continueUrl,
        ], $statusCode);
    }
}
