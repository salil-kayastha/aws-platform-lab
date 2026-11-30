# Account-wide defaults that are cheap (free) and prevent common mistakes.

resource "aws_iam_account_alias" "this" {
  count         = var.account_alias == "" ? 0 : 1
  account_alias = var.account_alias
}

# Block public S3 buckets/objects across the whole account, not just one bucket.
resource "aws_s3_account_public_access_block" "this" {
  count                   = var.enable_account_guardrails ? 1 : 0
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Every new EBS volume and snapshot in this region is encrypted.
resource "aws_ebs_encryption_by_default" "this" {
  count   = var.enable_account_guardrails ? 1 : 0
  enabled = true
}

# Only matters for IAM users. Humans should sign in via IAM Identity Center instead.
resource "aws_iam_account_password_policy" "this" {
  count                          = var.enable_account_guardrails ? 1 : 0
  minimum_password_length        = 14
  require_lowercase_characters   = true
  require_uppercase_characters   = true
  require_numbers                = true
  require_symbols                = true
  allow_users_to_change_password = true
  password_reuse_prevention      = 24
  max_password_age               = 90
}
