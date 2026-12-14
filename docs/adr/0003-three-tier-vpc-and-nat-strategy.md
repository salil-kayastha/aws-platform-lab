# ADR 0003: Three-tier VPC across two AZs, NAT mode as a switch

- **Status:** Accepted
- **Date:** 2026-12-14
- **Phase:** 1

## Context

Every later phase sits in this network: an ALB and ECS Fargate (Phase 2), RDS Multi-AZ
(Phase 3), Lambda (Phase 5) and EKS (Phase 7). The VPC CIDR and subnet sizes are
painful to change once workloads exist, so they need to be right first time.

NAT Gateways are the main cost: roughly US$0.06/hour each in ap-southeast-2 (about
US$43/month) plus a per-GB processing fee. One per AZ is the production pattern; for a lab
that's torn down after each session it doubles the bill for little benefit.

## Decision

1. **One /16 per environment** (`10.20.0.0/16` for the lab), leaving room for more VPCs
   later without overlap (peering and Transit Gateway need non-overlapping ranges).
2. **Three tiers, one subnet per tier per AZ, 2 AZs** (3 supported):

   | Tier | Size | Example (AZ a) | Route to internet | Used by |
   |---|---|---|---|---|
   | public | /24 | 10.20.0.0/24 | Internet Gateway | ALB, NAT Gateway |
   | app | /20 | 10.20.16.0/20 | NAT Gateway | ECS tasks, Lambda ENIs, EKS nodes and pods |
   | data | /24 | 10.20.240.0/24 | none | RDS |

   App subnets are the large ones because every Fargate task and every EKS pod (VPC CNI)
   uses a VPC IP. The public tier holds almost nothing, so a /24 is plenty.
3. **NAT is a variable**, `nat_mode = none | single | per_az`. The lab default is `single`;
   production would be `per_az`. App route tables are already one per AZ, so switching to
   `per_az` is a variable change with no refactor.
4. **S3 gateway endpoint always on** (free). It also carries ECR image layers, which are
   stored in S3, so most image-pull traffic skips the NAT.
5. **Interface endpoints opt-in** (`enable_interface_endpoints`), at roughly US$0.01/hour
   per endpoint per AZ. Five endpoints across 2 AZs cost more than one NAT Gateway, so they're
   worth it only for `nat_mode = none` or for compliance reasons, not to save money here.
6. **Security groups are the main traffic control.** NACLs stay at the default allow-all,
   because stateless rules add ephemeral-port maintenance for little gain at this size. The
   default security group is emptied so nothing uses it by accident.
7. **Flow logs to CloudWatch Logs**, 7-day retention, `ALL` traffic, 60s aggregation. Easy
   to query with Logs Insights while learning; revisit S3 + Athena in Phase 9.

## Alternatives considered

- **terraform-aws-modules/vpc:** production-grade and widely used, but it hides the
  routing that this phase is meant to show. Raw resources keep it readable at ~200 lines.
- **NAT instance (e.g. fck-nat on a t4g.nano):** a fraction of the cost, but you own patching
  and failover. Worth a look in Phase 9 (cost).
- **IPv6 / dual-stack with an egress-only IGW:** removes NAT for IPv6 traffic, but not every
  AWS endpoint and third-party API supports IPv6 yet. Out of scope for now.

## Consequences

- `single` mode means an outage in AZ a cuts outbound internet for the app tier in both AZs.
  That's accepted for the lab and called out in the Phase 10 game day.
- The data tier can't reach the internet at all, so RDS can't be used as a jump host and
  nothing in it can exfiltrate data directly.
- Subnet IDs are exported as outputs; later stacks read them via `terraform_remote_state`.
