# Postmortem 0001 — after a rollback `/info` reported the wrong version

**Date:** 2026-12-18 · **Severity:** low (no user impact, wrong metadata) · **Status:** fixed in v1.1.1

## Summary
During the rollback drill (`rollback.yml`, production v1.1.0 → previous revision) the pods correctly went
back to the v1.0.0 image, but `/info` and the home page still said `v1.1.0` / git `33fc2ef`.

## Timeline (UTC)
- 13:44 release v1.1.0 approved and rolled out under load (55 531 requests, 0 errors).
- 13:48 rollback workflow approved; `kubectl rollout undo` → revision 3 = `deploy v1.0.0`.
- 13:49 `ops/healthcheck.sh` → `"version":"v1.1.0"` while the pod hash was the v1.0.0 ReplicaSet. Detected.
- 13:55 fix merged (this PR), released as v1.1.1.

## Root cause
`APP_VERSION` and `GIT_SHA` were stored in the `campus-app-config` ConfigMap. `rollout undo` restores the pod
template of an older ReplicaSet (image, env, probes), but a ConfigMap is a separate object and keeps its latest
value. So the old code read the new version string.

## Fix
Release metadata is now plain `env` in the Deployment pod template (`k8s/base/deployment.yaml`), so it is part of
every ReplicaSet and is rolled back together with the image. `ops/rollback.sh` prints the restored version.

## Lessons
- Anything that must match the running code (version, feature flags tied to a release) belongs to the pod template
  or the image, not to a shared ConfigMap.
- Rollback drills catch real defects; the drill stays in the release checklist (README → Rollback).
