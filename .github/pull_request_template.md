## Deploy

- Service:
- From → to: `<old tag>` → `<new tag>`
- New line in versions.env (tag and digest):
- Green CI run of this version in our team repository (link):
- Migrations in this version (none / list):

## Checklist

- [ ] I changed only my service's existing line in `versions.env` (no new line, no other service).
- [ ] The tag in that line exists in GHCR and points to that digest (copied from the release run summary).
- [ ] The GHCR package is public.
- [ ] `env/<service>.env`: no secret values (only `${...}` from `.env`), no debug mode, compose service names (not `localhost`) for other services and brokers.
- [ ] A new secret my service needs is added to `.env.example` in this pull request, named `<CALLER>_TO_<CALLEE>_<WHAT>` if two services share it.
- [ ] On a fresh, empty database the service creates its own tables (migrations run at startup).

## Rollback

If `verify` or the smoke test fails after merge: revert this pull request. Is the previous image still
compatible with the database after this version's migrations? (yes / no, why)
