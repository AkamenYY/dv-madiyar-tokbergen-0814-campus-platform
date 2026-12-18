# 0003 — Staging runs the same image with SQLite; production runs MySQL

**Status:** accepted

**Context.** CD must deploy every merge to main, and only a tagged, approved release goes to production.
A second MySQL + ClickHouse for staging would not fit in the two lab VMs' memory.

**Decision.** `campus-staging` runs the exact production image (same SHA) with one replica and SQLite on an
emptyDir, reachable at `staging.<ip>.nip.io`. Production (`campus`) gets the image only on a `v*` tag after
manual approval of the GitHub Environment `production`, with the semver tag added to the same ECR image.

**Alternatives.** Staging sharing the production database (risk of test data in prod); a full second stack
(memory); no staging (every merge straight to prod).

**Consequences.** Staging proves that the image starts, passes probes and serves HTTP. It does not test MySQL
migrations/privileges; those are covered by the production health check right after deploy and by rollback.
