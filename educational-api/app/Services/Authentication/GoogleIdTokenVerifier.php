<?php

namespace App\Services\Authentication;

use Firebase\JWT\JWK;
use Firebase\JWT\JWT;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use RuntimeException;
use Throwable;

class GoogleIdTokenVerifier
{
    /**
     * @return array{sub: string, email: string, email_verified: bool, name: string}
     */
    public function verify(string $idToken): array
    {
        try {
            $approvedClientIds = $this->approvedClientIds();

            $claims = JWT::decode(
                $idToken,
                JWK::parseKeySet($this->googleJwks(), 'RS256')
            );

            $audience = $claims->aud ?? null;
            $audiences = is_array($audience) ? $audience : [$audience];

            if (
                ! in_array(
                    $claims->iss ?? null,
                    ['accounts.google.com', 'https://accounts.google.com'],
                    true
                )
                || array_intersect($approvedClientIds, $audiences) === []
                || ! is_string($claims->sub ?? null)
                || ! is_string($claims->email ?? null)
                || filter_var($claims->email, FILTER_VALIDATE_EMAIL) === false
                || ($claims->email_verified ?? false) !== true
            ) {
                Log::warning('Google ID token claims validation failed.', [
                    'issuer' => $claims->iss ?? null,
                    'audience' => $audiences,
                    'accepted_audience' => array_intersect(
                        $approvedClientIds,
                        $audiences
                    ) !== [],
                    'email_verified' => $claims->email_verified ?? false,
                ]);

                throw new RuntimeException(
                    'Google identity claims are invalid.'
                );
            }

            return [
                'sub' => $claims->sub,
                'email' => mb_strtolower($claims->email),
                'email_verified' => true,
                'name' => is_string($claims->name ?? null)
                    ? $claims->name
                    : '',
            ];
        } catch (Throwable $exception) {
            Log::error('Google ID token verification failed.', [
                'exception' => get_class($exception),
                'message' => $exception->getMessage(),
                'previous_message' => $exception->getPrevious()?->getMessage(),
            ]);

            throw new RuntimeException(
                'The Google ID token is invalid or expired.',
                previous: $exception
            );
        }
    }

    /**
     * @return array{keys: array<int, array<string, mixed>>}
     */
    private function googleJwks(): array
    {
        return Cache::remember(
            'google.identity.jwks',
            now()->addHours(6),
            function (): array {
                $response = Http::acceptJson()
                    ->connectTimeout(15)
                    ->timeout(30)
                    ->get('https://www.googleapis.com/oauth2/v3/certs');

                $jwks = $response->throw()->json();

                if (
                    ! is_array($jwks)
                    || ! isset($jwks['keys'])
                    || ! is_array($jwks['keys'])
                ) {
                    throw new RuntimeException(
                        'Google signing keys are unavailable.'
                    );
                }

                Log::info('Google signing keys successfully retrieved.');

                return $jwks;
            }
        );
    }

    /**
     * @return list<string>
     */
    private function approvedClientIds(): array
    {
        $clientIds = config('services.google.client_ids', []);

        $approvedClientIds = array_values(
            array_filter(
                $clientIds,
                fn (mixed $clientId): bool =>
                    is_string($clientId) && $clientId !== ''
            )
        );

        if ($approvedClientIds === []) {
            throw new RuntimeException(
                'Google sign-in is not configured.'
            );
        }

        return $approvedClientIds;
    }
}
