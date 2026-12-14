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
  description = "Home region for the lab. ap-southeast-2 (Sydney) mirrors an Australian client."
  type        = string
  default     = "ap-southeast-2"
}

variable "account_alias" {
  description = "Friendly account alias for the sign-in URL. Leave empty to skip."
  type        = string
  default     = ""
}

variable "alert_emails" {
  description = "Email addresses that receive budget and cost-anomaly alerts."
  type        = list(string)

  validation {
    condition     = length(var.alert_emails) > 0
    error_message = "Provide at least one email so cost alerts reach someone."
  }
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget in USD. Alerts fire at 50%, 80% and 100% (actual) and 100% (forecast)."
  type        = number
  default     = 25
}

variable "anomaly_threshold_usd" {
  description = "Cost Anomaly Detection alerts when a single anomaly's impact exceeds this amount."
  type        = number
  default     = 5
}

variable "enable_billing_resources" {
  description = "Create Budgets and Cost Anomaly Detection. Only turn off if billing is managed elsewhere (e.g. an AWS Organization)."
  type        = bool
  default     = true
}

variable "enable_account_guardrails" {
  description = "Account-wide settings (S3 public access block, EBS default encryption, password policy)."
  type        = bool
  default     = true
}

variable "github_repository" {
  description = "owner/repo allowed to assume the CI role via GitHub OIDC (used from Phase 4). Empty to skip."
  type        = string
  default     = ""
}

variable "state_bucket_force_destroy" {
  description = "Allow destroying the state bucket even if it holds objects. Keep false; set true only to retire the lab."
  type        = bool
  default     = false
}
