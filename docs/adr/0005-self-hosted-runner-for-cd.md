# 0005 — CD through a self-hosted runner on the k3s server

**Status:** accepted

**Context.** CI/CD must not use long-lived cloud keys. Learner Lab can't create an OIDC role for GitHub,
and its access keys expire every few hours.

**Decision.** PR checks (lint, tests, gitleaks, Trivy, pip-audit, checkov, password policy) run on
GitHub-hosted runners and need no cloud access. Build/push/deploy jobs (`cd.yml`, `release.yml`,
`rollback.yml`) run on a self-hosted runner on the k3s server, which uses the instance role for kubectl,
pulling from ECR, S3 and Secrets Manager. Those workflows trigger only on push to main, tags or manual
dispatch — never on pull requests.

**Accepted exception.** In Learner Lab, LabRole is **read-only on ECR**; only the lab user can push. So the
single "push to ECR" step reads the *current lab session* credentials (`AWS_ACCESS_KEY_ID`,
`AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`) from GitHub Actions secrets. They are short-lived (they stop
working when the lab session ends), GitHub masks them in logs, and `ops/gh-set-lab-creds.sh` replaces them at
the start of each session. The course rules allow short-lived Learner Lab credentials in CI when documented.

**Alternatives.** Short-lived lab keys in GitHub secrets (allowed if documented, but expire every session);
OIDC (impossible without IAM role creation).

**Consequences.** No long-lived keys anywhere; the only cloud secret in GitHub expires with the lab session. The runner must be online (it restarts with the VM). A public repo
with a self-hosted runner is risky if PRs could run on it; that is prevented by the triggers above.
