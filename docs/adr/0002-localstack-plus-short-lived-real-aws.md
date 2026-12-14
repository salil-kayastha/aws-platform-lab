# ADR 0002: Simulate on LocalStack, verify on short-lived real AWS

- **Status:** Superseded by [ADR 0004](0004-mocked-tests-plus-short-lived-real-aws.md) (2026-12-14)
- **Date:** 2026-11-30
- **Phase:** 0

## Context

The lab should feel like real production work without a large AWS bill. Some services are
cheap to leave running (S3, IAM); others cost money every hour (NAT Gateway, EKS control
plane, RDS Multi-AZ, ALB).

## Decision

1. **Iterate on LocalStack** (free tier) for services it emulates well: S3, IAM, STS,
   Lambda, SQS, DynamoDB, EventBridge, CloudWatch Logs, Secrets Manager.
2. **Verify on real AWS** in short sessions, then `terraform destroy` everything except `bootstrap`.
3. Billing resources (Budgets, Cost Anomaly Detection) are behind `enable_billing_resources`,
   because LocalStack does not emulate them.
4. Kubernetes work is rehearsed on a local cluster (kind/Talos) before short-lived EKS sessions.

## Consequences

- Fast, free feedback loop for most of the code.
- Some behaviour (IAM policy evaluation, service quotas, real networking) only shows up on
  real AWS, so each phase still ends with a real-AWS verification step.
- Runbooks must include a teardown section and a "check nothing is left running" step.
