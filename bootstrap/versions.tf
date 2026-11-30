terraform {
  # 1.11+ for S3-native state locking (use_lockfile), so no DynamoDB table is needed.
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Bootstrap starts with LOCAL state (the bucket doesn't exist yet).
  # After the first apply, copy backend.tf.example to backend.tf and run
  #   terraform init -migrate-state
  # to move this stack's own state into the bucket it just created.
}
