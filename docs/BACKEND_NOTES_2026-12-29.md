# Backend notes from the mobile app review — 29 Dec 2026

Reviewed against `main` @ a46b161. The backend is in good shape overall (webhook signature + idempotency, refresh-token rotation, upload type sniffing, roster ownership checks, chat tickets). These items need attention:

## 1. HIGH — Public appeal lookup leaks personal data
`GET /runners/appeals/by-email?email=` is `@Public()`. Anyone who knows or guesses an email gets that person's late-entry appeals, including the free-text `reason` and the staff `adminNote`.
**Fix:** remove the public route, or require a one-time code / emailed link; never return `reason` or `adminNote` without sign-in. Add a strict throttle.
(`runners.controller.ts` ~line 72, `runners.service.ts getLateAppeals`)

## 2. MEDIUM — ORGANIZER role is half-defined
`Role.ORGANIZER` exists and comments say admin routes allow "ORGANIZER / SUPER_ADMIN", but `STAFF_ROLES = [SUPER_ADMIN]` and ~8 service checks use `role === 'SUPER_ADMIN'` (e.g. tourism `deleteReview`). Settle ORGANIZER's permissions in one place before building "super admin creates admins".
(The app now refuses ORGANIZER sign-in like SUPER_ADMIN.)

## 3. MEDIUM — Login lockout and rate limits are in memory
`LoginLockout` and the throttler store live in process memory: they reset on every restart/deploy and do not work across more than one instance. Lockout is keyed only on the identifier, so anyone can lock a real user out by typing wrong passwords for their email.
**Fix:** move to Redis/DB, and key lockout on identifier + IP (or add captcha after N failures).

## 4. Endpoints the app is waiting for
| Need | Why |
|---|---|
| Device token register/unregister + push sending | Push notifications (in-app inbox already works) |
| OTP send/verify, Google/Apple token exchange | Mobile login options in the PRD |
| Runner ID-document upload | PRD F-06-005 |
| Public home content: stats, sponsors list, testimonials, event video | Home page sections |
| Public expo: vendor directory, schedule, booth map | Expo section |
| Live timing feed (socket or polling) | Live results on race day |
| Invoice PDFs for sponsor / corporate / vendor | Partner billing |

Please tell the app team when runner (Anwar) and vendor (Sambhu) changes merge to `main`, so the app can be synced the same day.
