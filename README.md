# AWS Platform Lab

A production-style AWS platform built from scratch with Terraform, one phase at a time,
and documented as I go. Each phase ships code, an architecture decision record (ADR),
a runbook, and a blog post on [salilkayastha.com.np/blog](https://salilkayastha.com.np/blog).

```
Users → ALB → ECS Fargate (API) → RDS PostgreSQL
           ↘ Lambda (events, scheduled jobs) → S3
GitHub Actions (OIDC) → Terraform plan/apply → ECR → deploy
CloudWatch + Prometheus/Grafana → SNS/Slack alerts
```

Home region: **ap-southeast-2 (Sydney)**.

## Phases

| # | Phase | Status | Docs |
|---|---|---|---|
| 0 | Account foundation: state bucket, budgets, guardrails, GitHub OIDC | 🚧 in progress | [runbook](docs/runbooks/phase-0-foundation.md) |
| 1 | Network: VPC, subnets across 2 AZs, NAT, endpoints, flow logs | 🚧 in progress | [runbook](docs/runbooks/phase-1-network.md) · [ADR](docs/adr/0003-three-tier-vpc-and-nat-strategy.md) |
| 2 | ECS Fargate service behind an ALB, autoscaling | ⏳ | |
| 3 | RDS PostgreSQL Multi-AZ, Secrets Manager, failover & restore drills | ⏳ | |
| 4 | CI/CD: GitHub Actions + OIDC, plan on PR, apply on merge, scanning | ⏳ | |
| 5 | Serverless: Lambda, API Gateway, EventBridge | ⏳ | |
| 6 | Observability: CloudWatch, alarms, SLOs, Prometheus/Grafana | ⏳ | |
| 7 | EKS + ArgoCD, ECS vs EKS comparison | ⏳ | |
| 8 | Security & compliance: CloudTrail, GuardDuty, Security Hub, Config | ⏳ | |
| 9 | Cost optimisation: tagging, Infracost, Graviton, scheduling | ⏳ | |
| 10 | Game day: failure injection, postmortems | ⏳ | |

## Layout

```
bootstrap/        Phase 0. Long-lived: state bucket, budgets, guardrails, OIDC
network/          Phase 1. VPC, subnets, NAT, endpoints, flow logs (destroy after each session)
docs/adr/         Architecture decision records
docs/runbooks/    Step-by-step operating procedures
```

Every later stack stores state in the bootstrap bucket under its own key
(`network/terraform.tfstate`, `ecs/terraform.tfstate`, …). The bucket name lives in a
git-ignored `backend.hcl` (see `backend.hcl.example`), which `make plan` passes in.

## Cost rules

1. Budgets and anomaly alerts exist **before** anything else (Phase 0).
2. Everything is Terraform, so every stack except `bootstrap` gets destroyed at the end of each session.
3. Expensive pieces (NAT Gateway, EKS control plane, RDS Multi-AZ) run only during the session that needs them.
4. Iterate on LocalStack where it emulates the service; use real AWS to verify.

## Quick start

```bash
make help
make validate STACK=bootstrap        # no AWS credentials needed
make test STACK=network              # plan-only tests, mocked AWS provider

# Local simulation (Docker + `pip install terraform-local`)
make local-up && make local-apply

# Real AWS: see docs/runbooks/phase-0-foundation.md
```
