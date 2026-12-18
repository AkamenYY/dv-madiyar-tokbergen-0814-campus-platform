# Two EC2 VMs = k3s cluster (variant: k3s-2-nodes).
#   server: public subnet, Elastic IP, Traefik ingress on 80/443, NAT for the private subnet
#   agent : private subnet, no public IP, runs MySQL + ClickHouse (+ app replicas)
# Both use LabInstanceProfile: AWS API access through the instance role, no keys on disk.

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_eip" "server" {
  domain = "vpc"
  tags   = { Name = "${var.prefix}-server-eip" }
}

resource "aws_eip_association" "server" {
  instance_id   = aws_instance.server.id
  allocation_id = aws_eip.server.id
}

resource "aws_instance" "server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.server_instance_type
  subnet_id              = aws_subnet.public.id
  private_ip             = var.server_private_ip
  vpc_security_group_ids = [aws_security_group.server.id]
  iam_instance_profile   = var.instance_profile
  key_name               = "vockey" # Learner Lab key pair; port 22 stays closed unless var.ssh_cidr is set
  source_dest_check      = false # acts as NAT for the private subnet
  monitoring             = true
  ebs_optimized          = true

  user_data = templatefile("${path.module}/templates/server.sh.tftpl", {
    prefix              = var.prefix
    region              = var.region
    public_ip           = aws_eip.server.public_ip
    private_subnet_cidr = var.private_subnet_cidr
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 2          # pods (ESO, Fluent Bit, backups) reach the instance role
  }

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.prefix}-k3s-server" }

  lifecycle {
    ignore_changes = [ami] # a newer Ubuntu AMI must not recreate a running node
  }
}

resource "aws_instance" "agent" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.agent_instance_type
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.agent.id]
  iam_instance_profile   = var.instance_profile
  monitoring             = true
  ebs_optimized          = true

  user_data = templatefile("${path.module}/templates/agent.sh.tftpl", {
    prefix    = var.prefix
    region    = var.region
    server_ip = var.server_private_ip
    server_id = aws_instance.server.id
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.prefix}-k3s-agent" }

  lifecycle {
    ignore_changes = [ami]
  }

  # the agent needs the NAT route and the server to be up before it boots
  depends_on = [aws_route_table_association.private, aws_eip_association.server]
}
