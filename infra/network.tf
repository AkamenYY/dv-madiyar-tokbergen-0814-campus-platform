# Own VPC with the variant CIDR, one public and one private subnet.
# No NAT gateway (expensive): the k3s server doubles as a NAT instance
# for the private subnet (see templates/server.sh.tftpl, ADR 0002).

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "${var.prefix}-vpc" }
}

# Lock down the default security group: nothing uses it.
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.prefix}-default-sg-unused" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.prefix}-igw" }
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.public_subnet_cidr
  availability_zone = data.aws_availability_zones.available.names[0]
  tags              = { Name = "${var.prefix}-public" }
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = data.aws_availability_zones.available.names[0]
  tags              = { Name = "${var.prefix}-private" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = { Name = "${var.prefix}-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Private subnet: default route goes through the server's network interface (NAT instance).
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block           = "0.0.0.0/0"
    network_interface_id = aws_instance.server.primary_network_interface_id
  }
  tags = { Name = "${var.prefix}-private-rt" }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# --- firewall ---------------------------------------------------------------

resource "aws_security_group" "server" {
  name        = "${var.prefix}-server-sg"
  description = "k3s server: only 80/443 from the internet"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${var.prefix}-server-sg" }
}

resource "aws_security_group" "agent" {
  name        = "${var.prefix}-agent-sg"
  description = "k3s agent (private): only traffic from inside the VPC"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${var.prefix}-agent-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "server_http" {
  security_group_id = aws_security_group.server.id
  description       = "HTTP to Traefik ingress"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "server_https" {
  security_group_id = aws_security_group.server.id
  description       = "HTTPS to Traefik ingress"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_ingress_rule" "server_from_vpc" {
  security_group_id = aws_security_group.server.id
  description       = "k3s cluster traffic and NAT forwarding from inside the VPC"
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_ingress_rule" "agent_from_vpc" {
  security_group_id = aws_security_group.agent.id
  description       = "k3s cluster traffic from inside the VPC only"
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_ingress_rule" "server_ssh" {
  count             = var.ssh_cidr == "" ? 0 : 1
  security_group_id = aws_security_group.server.id
  description       = "Emergency SSH from one admin IP only"
  cidr_ipv4         = var.ssh_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_egress_rule" "server_all" {
  security_group_id = aws_security_group.server.id
  description       = "Outbound: packages, images, AWS APIs"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_egress_rule" "agent_all" {
  security_group_id = aws_security_group.agent.id
  description       = "Outbound via the NAT instance"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
