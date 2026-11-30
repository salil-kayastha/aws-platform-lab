output "account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "region" {
  value = data.aws_region.current.region
}

output "state_bucket" {
  description = "Use this as the bucket in every later stack's backend block."
  value       = aws_s3_bucket.state.bucket
}

output "backend_snippet" {
  description = "Paste into a new stack's backend.tf and change the key."
  value       = <<-EOT
    terraform {
      backend "s3" {
        bucket       = "${aws_s3_bucket.state.bucket}"
        key          = "CHANGE-ME/terraform.tfstate"
        region       = "${data.aws_region.current.region}"
        encrypt      = true
        use_lockfile = true
      }
    }
  EOT
}

output "github_ci_role_arn" {
  description = "Set as AWS_ROLE_ARN in GitHub Actions (Phase 4)."
  value       = try(aws_iam_role.github_ci[0].arn, null)
}
