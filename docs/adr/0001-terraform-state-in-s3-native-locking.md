# ADR 0001: Terraform state in S3 with native locking

- **Status:** Accepted
- **Date:** 2026-11-30
- **Phase:** 0

## Context

Every stack in this lab needs shared, durable state that CI (GitHub Actions) and my laptop
can both use, with locking so two applies can't corrupt it.

The long-standing pattern is an S3 bucket plus a DynamoDB table for locks. Since Terraform
1.10 (GA in 1.11), the S3 backend can lock using a `.tflock` object in the bucket itself
(`use_lockfile = true`), and DynamoDB locking is deprecated.

## Options

| Option | Pros | Cons |
|---|---|---|
| S3 + DynamoDB lock table | Widely documented | Extra resource and IAM; deprecated path |
| **S3 with `use_lockfile`** | One resource, simpler IAM, the direction Terraform is going | Needs Terraform ≥ 1.11 |
| HCP Terraform | Managed UI, runs, policies | Another account/vendor; hides the AWS details this lab is meant to practise |

## Decision

Use one S3 bucket with `use_lockfile = true`, versioning, SSE-S3 encryption, public access
blocked, ACLs disabled, a TLS-only bucket policy and a 90-day non-current version expiry.

The bootstrap stack creates the bucket with local state, then migrates its own state into
the bucket (`terraform init -migrate-state`).

## Consequences

- Minimum Terraform version is 1.11, pinned in `required_version`.
- CI needs only `s3:ListBucket` on the bucket and `s3:GetObject`/`PutObject`/`DeleteObject` on objects.
- Recovery from bad state = restore a previous object version.
- The bucket is long-lived; `bootstrap` is never destroyed as part of normal teardown.
