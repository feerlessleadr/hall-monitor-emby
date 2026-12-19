# Limit off for the rest of the day (plugin 2.6.0.0, ApiLevel 8)

Switches one user's amount limits (daily, weekly, monthly, yearly) off until that user's next daily reset time (the "Reset time of day" setting, not midnight). Time windows and time-outs still apply.

## Routes (all `POST`, JSON body, under `/emby/HallMonitor/`)
| Route | Body | Auth |
|---|---|---|
| `Public/SuspendLimits` | `{ "UserId": "<Emby user id>", "Source": "app", "Reason": "optional, 80 chars" }` | `X-HallMonitor-Api-Key` and `X-Emby-Token` |
| `Public/ResumeLimits` | same | same |
| `SuspendLimits`, `ResumeLimits` | `{ "UserId", "Reason" }` (source is "plugin") | admin token |

Both return no body on success (204 not asserted, but live-tested 2026-12-18), including `ResumeLimits` when nothing was suspended. Errors come back as a message (400 for a name or unknown user, 403 for a wrong key or non-admin, verified live 2026-12-18): user id not in Limited Users, limiter disabled, or the user's limit switch is off. `UserId` must be the Emby user id (a name is rejected). Calling `SuspendLimits` again recomputes the end time (harmless).

## Status
Each row of `Public/Status` (and the websocket push) has `LimitsSuspendedUntil`, an ISO UTC time. `0001-01-01T00:00:00` means not suspended. While set: `BlockReason` is not `TimeLimitExceeded`; `Limits`, `SecondsRemaining` and the watched numbers still show the real values (so they can read over 100%). `ApiLevel` is 8. A client must treat a missing field (older plugin) as not suspended.

## Behavior notes
- Expires by itself at the next daily reset; it survives an Emby restart.
- Resuming early blocks the user at once if a limit is already used up.
- Weekly, monthly and yearly counters are not reset when it ends, so the next day can still be blocked by those.
- Events `LimitsSuspended` and `LimitsResumed` are written to the plugin event log.
