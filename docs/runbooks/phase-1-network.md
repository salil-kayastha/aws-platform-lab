# Runbook: Phase 1, Network

**Goal:** a three-tier VPC across two AZs (public / app / data), with NAT egress for the app
tier, a free S3 gateway endpoint and VPC Flow Logs, proved working from a private instance.

**Time:** ~45 min · **Cost while running (Sydney, `nat_mode = single`):** about US$0.07/hour.
NAT Gateway ~US$0.06/hour, its public IPv4 ~US$0.005/hour, the test instance under US$0.01/hour,
flow logs a few cents. **Destroy at the end of the session.**

Prerequisite: Phase 0 applied, `AWS_PROFILE=lab` logged in (`aws sso login --profile lab`).

---

## 1. Point the stack at the state bucket (once)

```bash
cp backend.hcl.example backend.hcl
terraform -chdir=bootstrap output -raw state_bucket    # paste into backend.hcl
```

## 2. Test without AWS (free)

```bash
make validate STACK=network
make test STACK=network          # mocked provider: CIDR plan, NAT modes, guards
```

Optional, on LocalStack: `make local-up && make local-apply STACK=network`.
This only proves the Terraform applies; LocalStack doesn't actually route packets.

## 3. Apply with the test instance on

```bash
cp network/terraform.tfvars.example network/terraform.tfvars
# set enable_test_instance = true
make plan STACK=network
make apply STACK=network
terraform -chdir=network output
```

Expected: ~35 resources with the defaults (VPC, 6 subnets, 4 route tables, IGW, NAT and EIP,
S3 endpoint, flow log and its role, test instance and its role).

## 4. Verify

```bash
cd network
VPC=$(terraform output -raw vpc_id)
I=$(terraform output -raw test_instance_id)
NAT_IP=$(terraform output -json nat_public_ips | jq -r '.[0]')
```

| Check | Command | Expected |
|---|---|---|
| Subnets and tiers | `aws ec2 describe-subnets --filters Name=vpc-id,Values=$VPC --query 'Subnets[].[Tags[?Key==\`Name\`]\|[0].Value,CidrBlock]' --output table` | 6 subnets matching ADR 0003 |
| Data tier is isolated | `aws ec2 describe-route-tables --filters Name=tag:Name,Values=platform-lab-data --query 'RouteTables[].Routes[]'` | `local` and the S3 prefix-list route only; no `0.0.0.0/0` |
| Default SG is empty | `aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC Name=group-name,Values=default --query 'SecurityGroups[].[IpPermissions,IpPermissionsEgress]'` | `[[[], []]]` |
| Instance has no public IP | `aws ec2 describe-instances --instance-ids $I --query 'Reservations[].Instances[].PublicIpAddress'` | `[]` |

Then from inside the private subnet (needs the
[Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)):

```bash
aws ssm start-session --target $I
# inside the session:
curl -s https://checkip.amazonaws.com          # must equal $NAT_IP
curl -sI https://s3.ap-southeast-2.amazonaws.com | head -1    # goes via the S3 gateway endpoint
curl -m 5 http://10.20.240.10 || echo "no listener (expected; nothing in the data tier yet)"
exit
```

Flow logs (give them 1–2 minutes):

```bash
aws logs start-query --log-group-name /vpc/platform-lab/flow-logs \
  --start-time $(date -v-15M +%s) --end-time $(date +%s) \
  --query-string 'fields @timestamp, srcAddr, dstAddr, dstPort, action | filter action="REJECT" | sort @timestamp desc | limit 20'
aws logs get-query-results --query-id <id from above>
```

Expect REJECT records from internet scanners hitting the NAT's public IP. That's normal, and
it's a good screenshot for the post.

## 5. Teardown (every session)

```bash
make destroy STACK=network
aws ec2 describe-nat-gateways --filter Name=state,Values=available --query 'NatGateways[].NatGatewayId'   # []
aws ec2 describe-addresses --query 'Addresses[].PublicIp'                                                  # []
```

NAT Gateway deletion takes a minute or two, and the EIP releases after it. If `destroy` times out
on the IGW or a subnet, rerun it: something still holds an ENI.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `TargetNotConnected` on `start-session` | SSM agent needs ~1–2 min after boot; or no NAT route (check `nat_mode`) |
| `SessionManagerPlugin is not found` | Install the Session Manager plugin for the AWS CLI |
| `curl checkip` hangs | App route table missing `0.0.0.0/0 → nat-…`, or the NAT is still `pending` |
| `DependencyViolation` on destroy | An ENI from another stack (ECS, Lambda) is still in a subnet; destroy that stack first |
| `Backend initialization required` | Run `make plan`, which passes `-backend-config=../backend.hcl` |
| No flow log records | Wait 1–2 min; check the role trust policy's `aws:SourceAccount` matches the account |
