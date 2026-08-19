# aws-devsecops-pipeline

A GitHub Actions CI/CD pipeline that authenticates to AWS with OIDC, zero long-lived keys anywhere, security-scans every infrastructure change with checkov, tfsec, and gitleaks, and deploys a demo service with Terraform.

## Why I built this

Stolen long-lived AWS access keys are one of the most common ways cloud accounts get compromised, and CI systems are one of the most common places keys leak from. This project is the fix I'd want in any team I join: the pipeline holds no AWS credentials at all, every pull request gets security-scanned before a human even reviews it, and only code merged to `main` can touch the account, through one narrowly-trusted role.

## What this demonstrates

- OIDC federation between GitHub Actions and AWS IAM: short-lived STS credentials, a trust policy pinned to one repository, no stored secrets
- Shift-left security scanning: checkov and tfsec for IaC misconfigurations, gitleaks for secrets across the entire git history, all blocking merge on failure
- Suppression discipline: every skipped check lives in `.checkov.yml` or an inline `#tfsec:ignore:` comment with a written justification, no silent ignores
- Deployment safety: concurrency-grouped applies (no racing `terraform apply`s), plan-then-apply, least-privilege deploy role scoped to exactly what `infra/` creates
- Knowing what bad looks like: `examples/insecure/` is a deliberately vulnerable Terraform file the scanners can be demonstrated against, never deployed, never scanned in CI, its fake key allow-listed explicitly

## Architecture

```mermaid
flowchart LR
    subgraph GitHub
        PR["Pull request"] --> CI["ci.yml<br/>fmt + validate<br/>checkov + tfsec + gitleaks"]
        CI -->|"all green"| M["Merge to main"]
        M --> D["deploy.yml"]
    end
    subgraph AWS
        OIDC["OIDC provider<br/>token.actions.githubusercontent.com"]
        ROLE["github-actions-deploy role<br/>trust: this repo only"]
        LAMBDA["hello Lambda + Function URL"]
    end
    D -->|"JWT"| OIDC --> ROLE
    ROLE -->|"short-lived STS creds"| D
    D -->|"terraform apply"| LAMBDA
```

**Why OIDC beats access keys:** a stored key is a permanent credential that works from anywhere for anyone who obtains it. With OIDC, the workflow requests a signed JWT from GitHub at run time and exchanges it with AWS STS for credentials that live minutes, only work because the deploy role's trust policy matches this exact repository (`repo:<org>/<repo>:*` on the token's `sub` claim), and can't be exfiltrated ahead of time because they don't exist yet. There is nothing in this repo's secrets to steal, `AWS_ROLE_ARN` is a repository *variable*, because a role ARN is an identifier protected by its trust policy, not by secrecy.

## Repository layout

```
bootstrap/            Applied ONCE by hand: the OIDC provider + deploy role
.github/workflows/
  ci.yml              PR gate: fmt, validate, checkov, tfsec, gitleaks
  deploy.yml          main-branch deploy: OIDC -> plan -> apply
infra/                What the pipeline deploys: hello Lambda + Function URL
  src/handler.py      The demo function (version + timestamp as JSON)
examples/insecure/    Deliberately broken Terraform for scanner demos, NEVER applied
.checkov.yml          Checkov config; every suppression has a written justification
.gitleaks.toml        Default rules + allow-list covering ONLY examples/insecure/
```

## Prerequisites

- An AWS account and credentials for the **one-time bootstrap apply only** (after that, no human or stored credentials deploy anything)
- Terraform >= 1.5 locally for the bootstrap
- A GitHub account; this project as a repository you own

## Deployment

1. **Fork/push this repo to GitHub** under your account, named `aws-devsecops-pipeline`.

2. **Bootstrap the trust anchor** (the only manual apply this project ever needs):

   ```bash
   cd bootstrap
   terraform init
   terraform apply -var "github_org=<your-github-username>"
   terraform output deploy_role_arn
   ```

3. **Give the repo the role ARN**: GitHub → repo → Settings → Secrets and variables → Actions → **Variables** → new variable `AWS_ROLE_ARN` = the output from step 2.

4. **Protect main** (Settings → Branches): require the `ci` checks to pass before merging. This is what makes the scanners a gate instead of a suggestion.

5. **Open a pull request** with any change under `infra/`, watch `ci.yml` run all four scan jobs. Merge it, watch `deploy.yml` assume the role via OIDC and apply. The workflow's final step prints the Function URL:

   ```bash
   curl <function_url>
   # {"service": "aws-devsecops-pipeline demo", "message": "Hello from a pipeline with zero long-lived AWS keys.", ...}
   ```

6. **See the scanners actually catch things** (locally, CI never scans this directory):

   ```bash
   pip install checkov && checkov -d examples/insecure
   tfsec examples/insecure
   gitleaks detect --no-git --source examples/insecure
   ```

   Expect findings like public S3 ACLs, a world-open SSH security group, an unencrypted EBS volume, and a hardcoded (deliberately fake, AWS-documentation-example) access key. Bump `var.app_version` in a PR to demo an end-to-end version rollout too.

## Cost

Effectively zero: one Lambda function (128 MB, arm64) invoked by hand sits comfortably inside the permanent free tier, and IAM/OIDC resources are free. GitHub Actions minutes are free for public repositories.

### Teardown

```bash
cd infra && terraform init && terraform destroy        # needs local AWS creds, or run via a workflow_dispatch job
cd ../bootstrap && terraform destroy
```

Note: if other pipelines in the account federate GitHub Actions, destroy only the role, not the shared OIDC provider.

## Design decisions

- **Function URL with `authorization_type = "NONE"`**, a deliberate, commented choice: the endpoint is a static, no-input hello document. Anything real gets `AWS_IAM` auth or API Gateway/CloudFront + WAF in front; the suppressions for this are written down in `.checkov.yml` with reasons.
- **`vars.AWS_ROLE_ARN`, not `secrets.`**, teaches the actual security model: the trust policy is the control. Pretending the ARN is a secret would misrepresent where the safety comes from.
- **CI scans only `bootstrap/` and `infra/`**, scanning `examples/insecure/` would force either a permanently red pipeline or blanket suppressions, both of which train people to ignore scanners. The insecure code is a local demo, and the gitleaks allow-list is path-scoped to exactly that directory.
- **`concurrency` with `cancel-in-progress: false`**, two merged PRs queue their applies instead of racing, and an in-flight apply is never killed halfway through a state change.
- **Bootstrap is manual on purpose**, something has to create the first trust anchor; doing it as a small, readable, one-time apply keeps the pipeline itself credential-free forever after.

## What I'd add next

- Remote state (S3 + DynamoDB locking) so deploys don't depend on runner-local state
- `terraform plan` posted as a PR comment for reviewable diffs before merge
- A GitHub Environment with required reviewers on `deploy`, adding a human approval gate for production
- OPA/Conftest policy-as-code checks (e.g. "no security group may allow 0.0.0.0/0") alongside the scanners
- Trivy container scanning once the demo grows a Docker image

## Screenshots

<!-- TODO after pushing to GitHub and running the pipeline:
  1. A pull request showing all four ci.yml checks green
  2. A ci.yml run FAILING on a deliberately bad change (e.g. add an open SG to infra/), red X on the checkov/tfsec job
  3. The deploy.yml run log showing "Configure AWS credentials via OIDC" succeeding with no stored secrets
  4. curl output of the Function URL showing the deployed version
-->

## About me

I'm Al Amin Bashir Afara, I spent seven years in IT (systems administration, infrastructure, and support) before completing a BSc in Computer Science, and I'm now focused on cloud security engineering on AWS. I'm open to remote cloud engineering and cloud security roles.

GitHub: https://github.com/aminafara123 · LinkedIn: https://www.linkedin.com/in/aminafara · Email: aminafara123@gmail.com

## License

MIT, see [LICENSE](LICENSE).
