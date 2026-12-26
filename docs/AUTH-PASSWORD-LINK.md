# Google account password access

This draft adds email/password sign-in to an existing Google mobile account without creating a second user or moving its squad. The user signs in with Google, opens Profile → Add email password, supplies a new password, and enters an eight-digit code sent to the account email. Both calls require the existing mobile bearer token. The code expires in ten minutes and permits five guesses. Only then can the same user ID sign in by email/password. Google sign-in remains available. Staff accounts cannot enable mobile password access.

## API addition

- `POST /api/v1/auth/link-password` requires a mobile bearer token and JSON `password`, `password_confirmation` (12–72 characters). On an eligible Google-only account it returns 202 with opaque `challenge_id`. Invalid form returns 422; an already linked or ineligible account returns 409.
- `POST /api/v1/auth/confirm-password-link` requires the same account's mobile bearer token and JSON `challenge_id`, `code` (eight digits). It returns 200 after setting the password. Wrong, expired or replayed codes return 422.
- `POST /api/v1/auth/login` continues using its existing payload and now accepts a verified Google account only when password access was explicitly linked. `GET /api/v1/auth/me` reports `provider: both` after linking.
- Password reset applies to any verified account with a linked password. It revokes current tokens per the existing reset behavior. Google-only accounts without a password stay ineligible for reset.

The existing `docs/openapi.yaml` on the auth branch is already malformed near line 47 and contains duplicate paths. Account 1 should repair and merge the full schema during backend review; this document records the precise addition without overwriting concurrent API work.

The local mail-log option is for isolated synthetic acceptance only. Real delivery, live Google proof and Android acceptance remain unverified.
