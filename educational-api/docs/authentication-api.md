# Authentication API (v1)

Base URL: `/api/v1/auth` · All responses are JSON: `{"success": bool, "message": string, "data": object|null}`.

## Configuration

| Variable | Purpose |
|---|---|
| `GOOGLE_CLIENT_IDS` | Comma-separated approved OAuth client IDs (web first, Android second). |
| `FRONTEND_PASSWORD_RESET_URL` | Frontend page that receives `?token=...&email=...` for password reset. |

## Endpoints

### POST /auth/google

Sign in / sign up with a Google ID token.

**Request**
```json
{ "id_token": "<Google ID token>" }
```

**Response 200 (existing or new Google user, roles already assigned or not)**
```json
{
  "success": true,
  "message": "Google sign-in successful.",
  "data": {
    "user": { "id": 1, "email": "user@example.com", "roles": [], "onboarding_required": true, "...": "see UserResource" },
    "token": "1|plainTextSanctumToken",
    "onboarding_required": true,
    "capabilities": []
  }
}
```
- `401` — invalid/expired token, unverified Google email, wrong audience/issuer.
- `403` — account not active.
- `409` — a password-based account already owns this email. Link explicitly instead (below). The existing account is never silently linked; its roles, profile and tutorial memberships are preserved.

### POST /auth/google/link (Sanctum required)

Explicitly link a Google identity to the authenticated password-based account.

**Request** `{ "id_token": "<Google ID token>" }`

**Response 200**: `{"message": "Google account linked successfully.", "data": {"user": {...}, "onboarding_required": bool, "capabilities": [...]}}`
**Errors**: `401` invalid token · `403` inactive account · `409` Google identity already bound to another user.

### POST /auth/onboarding (Sanctum required)

Complete onboarding for a role-less (typically Google-created) user. Only one of `student`, `teacher`, `tutorial_owner` may be chosen; the role is assigned server-side and privileged roles (`platform_admin`, `tutorial_staff`) can never be granted. Runs in a database transaction; never creates duplicate profiles or memberships.

**Request**
```json
{ "account_type": "student", "school_name": "JAMB College", "education_level": "senior_secondary", "date_of_birth": "2008-05-01" }
```
```json
{ "account_type": "teacher", "bio": "...", "qualification": "B.Ed", "years_experience": 5, "subjects": ["Mathematics"] }
```
```json
{ "account_type": "tutorial_owner", "tutorial_name": "Star Tutorials" }
```

**Response 200**
```json
{ "success": true, "message": "Onboarding completed successfully.", "data": { "user": {...}, "onboarding_required": false, "capabilities": ["student"] } }
```
**Errors**: `401` no token · `403` inactive account · `422` unapproved `account_type`, missing `tutorial_name`, or onboarding already completed.

### POST /auth/forgot-password

**Request** `{ "email": "user@example.com" }`

**Response 202 (always generic — never reveals whether the email is registered)**
```json
{ "success": true, "message": "If an account exists for that email, a password reset link has been sent.", "data": null }
```

The reset email links to `FRONTEND_PASSWORD_RESET_URL?token=<token>&email=<email>` (no dependency on any `password.reset` route).

### POST /auth/reset-password

**Request**
```json
{ "email": "user@example.com", "token": "<reset token>", "password": "NewSecret#2026", "password_confirmation": "NewSecret#2026" }
```

**Response 200**: `{"success": true, "message": "Password reset successful. Please sign in with your new password.", "data": null}`
**Errors**: `422` invalid/expired token or validation failure. On success all previous Sanctum tokens are revoked.

### Other endpoints

- `POST /auth/register` — password registration; assigns the chosen `account_type` role and creates the profile/tutorial.
- `POST /auth/login` — email + password; returns `data.token`.
- `POST /auth/logout` (Sanctum) — revokes the current token.
- `GET /auth/me` (Sanctum) — returns `data.user` (roles, profiles, memberships, `onboarding_required`).
- `POST /auth/email/verification-notification` (Sanctum) · `GET /auth/email/verify/{id}/{hash}` (signed).

## Tests

`tests/Feature/AuthenticationRecoveryAndGoogleTest.php` covers Google token validation (invalid, wrong audience/issuer, expired, unverified email), new/existing Google accounts, explicit password-account linking, inactive accounts, onboarding (all three account types, privileged-role prevention, duplicates), and the full password-reset flow (generic forgot response, frontend URL, valid/invalid/expired tokens, token revocation). The Google verifier is mocked; no live Google requests are made.
