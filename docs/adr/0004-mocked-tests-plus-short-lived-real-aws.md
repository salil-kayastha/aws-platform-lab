# ADR 0004: Mocked Terraform tests, then short-lived real AWS

- **Status:** Accepted (supersedes [ADR 0002](0002-localstack-plus-short-lived-real-aws.md))
- **Date:** 2026-12-14
- **Phase:** 1

## Context

ADR 0002 used LocalStack, a local AWS emulator in Docker, as a free rehearsal before real
AWS. In practice:

- It needs Docker plus `tflocal`, which is extra tooling just to rehearse.
- The services that matter most from Phase 1 onwards (VPC routing, NAT, ALB, RDS failover)
  are accepted by the emulator's API but don't behave like the real thing. A "successful"
  apply proves very little.
- Terraform's built-in `terraform test` with `mock_provider` (Terraform 1.7+) already gives
  a free, credential-free check of the logic that's easy to break: CIDR maths, `for_each`
  keys, feature flags, preconditions.

## Decision

Every stack goes through three steps, cheapest first:

1. `make validate STACK=…`: syntax and types. Free, no credentials.
2. `make test STACK=…`: plan-only tests against a mocked AWS provider. Free, no credentials.
3. Real AWS in a short session: `make plan`, review, `make apply`, verify with the runbook,
   then `make destroy`. Only `bootstrap` stays up between sessions.

LocalStack, its compose file and the `local-*` Make targets are removed.

## Consequences

- No Docker dependency; the only tools are Terraform and the AWS CLI.
- Anything that only shows up on real AWS (IAM evaluation, quotas, actual routing) is caught
  in step 3, which costs a little money, so sessions are planned and always end in a destroy.
- The Phase 0 budget (with alerts from 50%) is the safety net if a destroy is forgotten.
