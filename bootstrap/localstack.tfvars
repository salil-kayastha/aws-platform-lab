# Used with: make local-apply  (tflocal points the AWS provider at LocalStack)
project                    = "platform-lab"
region                     = "ap-southeast-2"
alert_emails               = ["dev@localhost"]
enable_billing_resources   = false # Budgets / Cost Explorer aren't emulated
enable_account_guardrails  = false # account-level APIs are partly emulated
state_bucket_force_destroy = true
github_repository          = "example/aws-platform-lab"
