# GitHub Actions → AWS without long-lived access keys.
# The provider is created now; the role is scoped to one repository and only
# gets permissions to read/write Terraform state. Phase 4 grants it more.

locals {
  enable_github_oidc = var.github_repository != ""
}

resource "aws_iam_openid_connect_provider" "github" {
  count          = local.enable_github_oidc ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  # AWS validates GitHub's certificate itself; no thumbprint needed on provider v5.81+/v6.
}

data "aws_iam_policy_document" "github_assume" {
  count = local.enable_github_oidc ? 1 : 0

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github[0].arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Only workflows from this repo can assume the role (any branch, PRs and environments).
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repository}:*"]
    }
  }
}

resource "aws_iam_role" "github_ci" {
  count                = local.enable_github_oidc ? 1 : 0
  name                 = "${var.project}-github-ci"
  assume_role_policy   = data.aws_iam_policy_document.github_assume[0].json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "state_access" {
  statement {
    sid       = "ListStateBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }

  statement {
    sid       = "ReadWriteStateAndLocks"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/*"]
  }
}

resource "aws_iam_role_policy" "github_ci_state" {
  count  = local.enable_github_oidc ? 1 : 0
  name   = "terraform-state"
  role   = aws_iam_role.github_ci[0].id
  policy = data.aws_iam_policy_document.state_access.json
}
