# 0001 — k3s on two EC2 VMs (no EKS)

**Status:** accepted

**Context.** The variant requires `k3s-2-nodes`. The project runs in AWS Academy Learner Lab: limited credit,
no IAM role creation, sessions that stop the VMs.

**Decision.** Two EC2 instances built by Terraform: a **server** (t3.large, public subnet, Elastic IP) running
the k3s control plane, Traefik ingress and the platform (Prometheus, Grafana, ESO), and an **agent** (t3.medium,
private subnet) for MySQL, ClickHouse and app replicas. The agent joins with a token passed through SSM
Parameter Store, so the token is not in Terraform state.

**Alternatives.** EKS ($0.10/h control plane plus nodes, heavier IAM that Learner Lab can't create);
one k3s node (no node-failure drill, worse variant fit); kind/k3d on a laptop (orchestration capped at half points).

**Consequences.** Cheap and fully in Terraform; k3s brings Traefik, local-path storage and metrics-server.
The control plane is a single point of failure, acceptable for a course project. Local-path volumes pin the
databases to the agent node.
