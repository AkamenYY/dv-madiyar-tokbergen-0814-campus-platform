# 0005 — CD through a self-hosted runner on the k3s server

**Status:** accepted

**Context.** CI/CD must not use long-lived cloud keys. Learner Lab can't create an OIDC role for GitHub,
and its access keys expire every few hours.

**Decision.** PR checks (lint, tests, gitleaks, Trivy, pip-audit, checkov, password policy) run on
GitHub-hosted runners and need no cloud access. Build/push/deploy jobs (`cd.yml`, `release.yml`,
`rollback.yml`) run on a self-hosted runner on the k3s server, which uses the instance role for ECR and
kubectl locally. Those workflows trigger only on push to main, tags or manual dispatch — never on pull requests.

**Alternatives.** Short-lived lab keys in GitHub secrets (allowed if documented, but expire every session);
OIDC (impossible without IAM role creation).

**Consequences.** No keys in GitHub at all. The runner must be online (it restarts with the VM). A public repo
with a self-hosted runner is risky if PRs could run on it; that is prevented by the triggers above.
