provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.project
      Phase     = "1-network"
      ManagedBy = "terraform"
      Repo      = "aws-platform-lab"
    }
  }
}

data "aws_caller_identity" "current" {}
