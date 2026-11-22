## Deploy

- Service:
- From → to: `<old tag>` → `<new tag>`
- New line in versions.env (tag and digest):
- Green CI run of this version in our team repository (link):
- Migrations in this version (none / list):

## Rollback

If `verify` or the smoke test fails after merge: revert this pull request. Is the previous image still
compatible with the database after this version's migrations? (yes / no, why)
