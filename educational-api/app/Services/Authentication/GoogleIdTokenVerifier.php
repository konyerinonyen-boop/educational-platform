<?php

namespace App\Services\Authentication;

use Firebase\JWT\JWT;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use RuntimeException;
use Throwable;

class GoogleIdTokenVerifier
{
    /** @return array{sub: string, email: string, email_verified: bool, name: string} */
    public function verify(string $idToken): array
    {
        $clientIds = config('services.google.client_ids', []);

        if ($clientIds === []) {
            throw new RuntimeException('Google sign-in is not configured.');
        }

        try {
            $header = json_decode(base64_decode(strtr(explode('.', $idToken)[0] ?? '', '-_', '+/')), true, flags: JSON_THROW_ON_ERROR);
            $kid = $header['kid'] ?? null;

            if (($header['alg'] ?? null) !== 'RS256') {
                throw new RuntimeException('Unsupported Google token algorithm.');
            }
            $certificates = Cache::remember('google.oauth.certificates', now()->addHours(6), function (): array {
                return Http::timeout(5)->get('https://www.googleapis.com/oauth2/v1/certs')->throw()->json();
            });

            if (! is_string($kid) || ! isset($certificates[$kid])) {
                Cache::forget('google.oauth.certificates');
                $certificates = Http::timeout(5)->get('https://www.googleapis.com/oauth2/v1/certs')->throw()->json();
                Cache::put('google.oauth.certificates', $certificates, now()->addHours(6));
            }

            if (! isset($certificates[$kid])) {
                throw new RuntimeException('Unknown Google signing key.');
            }

            $claims = JWT::decode($idToken, $certificates[$kid]);
            $issuer = $claims->iss ?? '';
            $audience = $claims->aud ?? '';
            $audiences = is_array($audience) ? $audience : [$audience];

            if (! in_array($issuer, ['accounts.google.com', 'https://accounts.google.com'], true)
                || array_intersect($audiences, $clientIds) === []
                || ! is_string($claims->sub ?? null)
                || ! filter_var($claims->email ?? null, FILTER_VALIDATE_EMAIL)
                || ($claims->email_verified ?? false) !== true) {
                throw new RuntimeException('Google identity claims are invalid.');
            }

            return [
                'sub' => $claims->sub,
                'email' => mb_strtolower($claims->email),
                'email_verified' => true,
                'name' => is_string($claims->name ?? null) ? $claims->name : '',
            ];
        } catch (Throwable $exception) {
            throw new RuntimeException('The Google ID token is invalid or expired.', previous: $exception);
        }
    }
}
