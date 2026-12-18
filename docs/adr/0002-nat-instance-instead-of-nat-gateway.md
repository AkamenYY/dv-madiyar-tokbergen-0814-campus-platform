# 0002 — The k3s server is the NAT for the private subnet

**Status:** accepted

**Context.** The agent node lives in a private subnet with no public IP, but it must pull images and packages.
A managed NAT gateway costs about $0.045/h + $0.045/GB (~$33/month), a big part of the lab budget.

**Decision.** The server has `source_dest_check = false` and a systemd unit (`campus-nat.service`) that turns on
IP forwarding and `iptables MASQUERADE` for `10.240.2.0/24`. The private route table sends `0.0.0.0/0` to the
server's network interface.

**Alternatives.** NAT gateway (simplest, expensive); both nodes public with a closed security group
(cheaper, but no real public/private split); VPC endpoints for ECR/S3 (interface endpoints cost money too and
don't cover Docker Hub / GitHub).

**Consequences.** Free and survives Learner Lab restarts. The server is also the single egress point: if it is
down, the agent can't pull new images (running pods keep working).
