# Later stacks read these with a terraform_remote_state data source
# (key = "network/terraform.tfstate").

output "vpc_id" {
  value = aws_vpc.main.id
}

output "vpc_cidr" {
  value = aws_vpc.main.cidr_block
}

output "azs" {
  value = local.azs
}

output "public_subnet_ids" {
  description = "For internet-facing ALBs (Phase 2)."
  value       = [for az in local.azs : aws_subnet.public[az].id]
}

output "app_subnet_ids" {
  description = "For ECS tasks, Lambda and EKS nodes."
  value       = [for az in local.azs : aws_subnet.app[az].id]
}

output "data_subnet_ids" {
  description = "For the RDS subnet group (Phase 3)."
  value       = [for az in local.azs : aws_subnet.data[az].id]
}

output "nat_public_ips" {
  description = "Egress IPs of the app tier. Allowlist these with third parties."
  value       = [for az in local.nat_azs : aws_eip.nat[az].public_ip]
}

output "endpoints_security_group_id" {
  value = try(aws_security_group.endpoints[0].id, null)
}

output "flow_log_group" {
  value = try(aws_cloudwatch_log_group.flow_logs[0].name, null)
}

output "test_instance_id" {
  description = "aws ssm start-session --target <this>"
  value       = try(aws_instance.test[0].id, null)
}
