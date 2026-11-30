provider "aws" {
  region = var.region

  # Every resource gets these tags, which makes cost reports and cleanup easy.
  default_tags {
    tags = {
      Project   = var.project
      Phase     = "0-foundation"
      ManagedBy = "terraform"
      Repo      = "aws-platform-lab"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
