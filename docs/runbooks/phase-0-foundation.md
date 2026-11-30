# Runbook: Phase 0, Account Foundation

**Goal:** a fresh AWS account that is safe to build in: no root usage, human access via
IAM Identity Center, cost alerts, account-wide guardrails, and a remote Terraform state bucket.

**Time:** ~45 min · **Cost:** ~$0/month (S3 state is cents; Budgets: first two free; Anomaly Detection: free)

---

## 1. Lock down the root user (console, manual)

> Root can't be managed safely by Terraform. Do this by hand once.

1. Sign in as root → **Security credentials** → assign an **MFA device** (passkey or authenticator app).
2. Confirm there are **no root access keys**. Delete any that exist.
3. **Account** → *IAM user and role access to Billing information* → **Activate**.
   (Without this, non-root users can't see Budgets or Cost Explorer.)
4. **Account** → *Alternate contacts* → set Billing / Operations / Security contacts.

## 2. Human access via IAM Identity Center (console, manual)

1. Open **IAM Identity Center** in `ap-southeast-2` → **Enable**.
   This creates an AWS Organization with this account as the management account (free).
2. **Users** → create your user, verify the email, register MFA.
3. **Permission sets** → create `AdministratorAccess` (predefined), session duration 4h.
4. **AWS accounts** → select this account → assign your user + `AdministratorAccess`.
5. Configure the CLI:

   ```bash
   aws configure sso --profile lab
   #   SSO start URL:  (from the Identity Center dashboard)
   #   SSO region:     ap-southeast-2
   aws sso login --profile lab
   export AWS_PROFILE=lab
   aws sts get-caller-identity          # should show an AWSReservedSSO_... role, NOT root
   ```

From here on, **never sign in as root** except for the few tasks that require it.

## 3. Rehearse on LocalStack (optional, free)

```bash
pip install terraform-local
make local-up
make local-apply          # creates the state bucket, OIDC provider and CI role locally
make local-destroy && make local-down
```

## 4. Apply bootstrap to real AWS

```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars    # set alert_emails, account_alias
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Expected: about 13–14 resources (state bucket and its settings, guardrails, budget, anomaly monitor and subscription; 3 more with `github_repository` set).

Add the AWS budget/anomaly sender addresses to your contacts so alerts don't land in spam.

## 5. Move bootstrap's own state into the bucket

```bash
terraform output -raw state_bucket
cp backend.tf.example backend.tf       # paste the bucket name in
terraform init -migrate-state          # answer "yes"
rm terraform.tfstate terraform.tfstate.backup
terraform plan                         # must show: No changes
```

## 6. Verify

| Check | Command / place | Expected |
|---|---|---|
| Caller is not root | `aws sts get-caller-identity` | `assumed-role/AWSReservedSSO_AdministratorAccess_…` |
| State bucket is private & versioned | `aws s3api get-bucket-versioning --bucket $B` | `"Status": "Enabled"` |
| TLS-only policy works | `aws s3 ls s3://$B --endpoint-url http://s3.ap-southeast-2.amazonaws.com` | `AccessDenied` |
| Account S3 public block | `aws s3control get-public-access-block --account-id $ACCOUNT` | all four `true` |
| EBS encryption default | `aws ec2 get-ebs-encryption-by-default` | `true` |
| Budget exists | Billing → Budgets | `platform-lab-monthly`, 4 alerts |
| Lock file appears during a run | run `terraform plan`, list `s3://$B/bootstrap/` meanwhile | `terraform.tfstate.tflock` while running |

## 7. Teardown

`bootstrap` is **long-lived**: it holds every other stack's state. Don't destroy it between sessions.

To retire the lab completely: destroy all other stacks first, then move bootstrap state back
to local (`rm backend.tf && terraform init -migrate-state`), set `state_bucket_force_destroy = true`,
apply, then `terraform destroy`.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `AccessDeniedException` on budgets | Step 1.3 (billing access for IAM) not done |
| `BucketAlreadyExists` | Name collision. The name includes account ID + region, so check `var.project` |
| `Error acquiring the state lock` | Another run holds the lock, or a crashed run left it: `terraform force-unlock <ID>` |
| Alert emails never arrive | Check spam; Anomaly Detection needs a few days of history before it can flag anything |
