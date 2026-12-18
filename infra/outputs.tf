output "public_ip" {
  description = "Elastic IP of the k3s server (ingress)"
  value       = aws_eip.server.public_ip
}

output "app_url" {
  value = "http://${aws_eip.server.public_ip}/"
}

output "staging_url" {
  value = "http://staging.${replace(aws_eip.server.public_ip, ".", "-")}.nip.io/"
}

output "grafana_url" {
  value = "http://grafana.${replace(aws_eip.server.public_ip, ".", "-")}.nip.io/"
}

output "server_instance_id" {
  value = aws_instance.server.id
}

output "agent_instance_id" {
  value = aws_instance.agent.id
}

output "agent_private_ip" {
  value = aws_instance.agent.private_ip
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "backups_bucket" {
  value = aws_s3_bucket.backups.bucket
}

output "files_bucket" {
  value = aws_s3_bucket.files.bucket
}

output "secret_name" {
  value = aws_secretsmanager_secret.campus.name
}

output "log_group" {
  value = aws_cloudwatch_log_group.campus.name
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "subnets" {
  value = {
    public  = "${aws_subnet.public.id} (${aws_subnet.public.cidr_block})"
    private = "${aws_subnet.private.id} (${aws_subnet.private.cidr_block})"
  }
}
