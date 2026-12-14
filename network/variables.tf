variable "project" {
  description = "Short project name, used as a prefix for resource names."
  type        = string
  default     = "platform-lab"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project))
    error_message = "Use 3-20 lowercase letters, digits or hyphens."
  }
}

variable "region" {
  description = "Home region for the lab."
  type        = string
  default     = "ap-southeast-2"
}

variable "vpc_cidr" {
  description = "VPC CIDR. Must be a /16; the subnet plan in vpc.tf carves it up (see ADR 0003)."
  type        = string
  default     = "10.20.0.0/16"

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr)) && endswith(var.vpc_cidr, "/16")
    error_message = "Provide a valid /16, e.g. 10.20.0.0/16."
  }
}

variable "az_count" {
  description = "Number of Availability Zones to spread subnets across."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "Use 2 or 3 AZs. One AZ isn't highly available; the CIDR plan stops at 3."
  }
}

variable "nat_mode" {
  description = <<-EOT
    Outbound internet for the private app subnets.
      none   - no NAT; app subnets reach AWS only via VPC endpoints (cheapest)
      single - one NAT Gateway in the first AZ (lab default; an AZ outage cuts egress)
      per_az - one NAT Gateway per AZ (production; no cross-AZ dependency)
  EOT
  type        = string
  default     = "single"

  validation {
    condition     = contains(["none", "single", "per_az"], var.nat_mode)
    error_message = "nat_mode must be none, single or per_az."
  }
}

variable "enable_interface_endpoints" {
  description = "Create interface (PrivateLink) endpoints. Each costs per hour per AZ, so off by default."
  type        = bool
  default     = false
}

variable "interface_endpoint_services" {
  description = "Interface endpoint services, as the suffix after com.amazonaws.<region>."
  type        = list(string)
  # What ECS Fargate needs to pull images and ship logs without NAT (Phase 2).
  default = ["ecr.api", "ecr.dkr", "logs", "secretsmanager", "sts"]
}

variable "enable_flow_logs" {
  description = "Send VPC Flow Logs to CloudWatch Logs."
  type        = bool
  default     = true
}

variable "flow_log_traffic_type" {
  description = "ALL, ACCEPT or REJECT. REJECT is cheapest; ALL is most useful while learning."
  type        = string
  default     = "ALL"

  validation {
    condition     = contains(["ALL", "ACCEPT", "REJECT"], var.flow_log_traffic_type)
    error_message = "flow_log_traffic_type must be ALL, ACCEPT or REJECT."
  }
}

variable "flow_log_retention_days" {
  description = "CloudWatch Logs retention for flow logs."
  type        = number
  default     = 7
}

variable "enable_test_instance" {
  description = "Launch a tiny instance in a private app subnet (SSM access, no SSH) to verify egress and flow logs."
  type        = bool
  default     = false
}
