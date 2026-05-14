# admin-hub-poc — AI-driven pipeline demo

A working POC that adds AI (Claude) to an existing GitLab + Terraform + AWS ECS platform.
One Spring Boot controller. One dev deployment. Three AI integration points.

---

## What's in this repo

```
admin-hub-poc/
├── src/main/java/com/ids/adminhub/
│   ├── AdminHubApplication.java          ← Spring Boot entry point
│   ├── model/AdminUser.java              ← Simple model
│   └── controller/
│       ├── AdminUserController.java      ← THE demo controller (5 endpoints)
│       └── AdminUserControllerTest.java  ← Unit tests (7 tests)
├── src/main/resources/application.yml   ← Config (in-memory, no DB needed)
├── Dockerfile                            ← Multi-stage, non-root, slim image
├── pom.xml                               ← Spring Boot 3.2, Java 17, Lombok
├── .gitlab-ci.yml                        ← Pipeline with all AI jobs
├── scripts/
│   ├── ai_explain_failure.sh             ← AI diagnoses build/deploy failures
│   ├── ai_tf_review.sh                   ← AI reviews Terraform plan, blocks destructive changes
│   └── ai_generate_cucumber.sh           ← AI generates Cucumber feature files
├── terraform/
│   ├── main.tf                           ← ECS Fargate, ALB, ECR, CloudWatch
│   ├── variables.tf
│   └── outputs.tf
└── cucumber/src/test/
    ├── resources/features/               ← AI-generated .feature files land here
    └── java/com/ids/adminhub/steps/      ← AI-generated step definitions land here
```

---

## API endpoints (dev)

| Method | Path | What it does |
|--------|------|-------------|
| GET | `/api/v1/admin/users` | List all users |
| GET | `/api/v1/admin/users/{id}` | Get user by ID |
| POST | `/api/v1/admin/users` | Create user |
| PUT | `/api/v1/admin/users/{id}` | Update user |
| DELETE | `/api/v1/admin/users/{id}` | Deactivate user (soft delete) |
| GET | `/api/v1/admin/users/health` | Health check (used by AI pipeline) |

---

## Step-by-step setup

### Step 1 — Add CI/CD variables in GitLab

Go to your GitLab project → Settings → CI/CD → Variables and add:

| Variable | Value | Protected | Masked |
|----------|-------|-----------|--------|
| `ANTHROPIC_API_KEY` | Your Claude API key from console.anthropic.com | ✅ | ✅ |
| `GITLAB_PAT` | GitLab Personal Access Token (api scope) | ✅ | ✅ |
| `AWS_ACCESS_KEY_ID` | IAM user with ECS/ECR/ALB permissions | ✅ | ✅ |
| `AWS_SECRET_ACCESS_KEY` | IAM secret | ✅ | ✅ |
| `AWS_DEFAULT_REGION` | e.g. `us-east-1` | ❌ | ❌ |

### Step 2 — Set up the S3 Terraform backend

```bash
aws s3 mb s3://ids-terraform-state --region us-east-1
aws s3api put-bucket-versioning \
  --bucket ids-terraform-state \
  --versioning-configuration Status=Enabled
```

Or update `terraform/main.tf` → `backend "s3"` to use your existing bucket.

### Step 3 — Rename the pipeline file

The file is named `gitlab-ci.yml` (without the dot) so it doesn't auto-trigger.
Rename it when ready:

```bash
mv gitlab-ci.yml .gitlab-ci.yml
git add .gitlab-ci.yml
git commit -m "feat: add AI-driven pipeline"
git push
```

### Step 4 — First pipeline run

On push to any branch the pipeline runs these stages automatically:

```
maven-build     → compiles + runs 7 unit tests
                  ↓ if FAILS → AI posts diagnosis to MR
ai-code-review  → Claude reviews your Java diff (MR pipelines only)
docker-build    → builds image, pushes to ECR
terraform-plan  → plans dev infrastructure
                  ↓ AI reviews the plan, BLOCKS if destructive
terraform-apply → creates ECS cluster + ALB + task on AWS
ai-health-verify→ polls until healthy, Claude writes Slack summary
ai-generate-tests [MANUAL] → Claude generates Cucumber .feature files
```

### Step 5 — Trigger the AI test generator

After the first successful deploy, go to the pipeline → click
`ai-generate-tests` → "Run". Claude will generate:
- `cucumber/src/test/resources/features/AdminUserController.feature`
- `cucumber/src/test/java/.../steps/AdminUserControllerSteps.java`

Review those files, fill in any business logic in the step definitions,
then commit them. The full Cucumber infrastructure is already wired in
your pipeline — just set `CUCUMBER_ENABLED: "true"` when ready.

---

## Testing the AI failure explainer locally

Break the build on purpose and push:

```java
// In AdminUserController.java — add a syntax error
public ResponseEntity<List<AdminUser>> listUsers() {
    this is not valid java
}
```

Push to a branch with an open MR. The `maven-build` job fails, and
within 30 seconds a GitLab MR comment appears explaining:
- Root cause (Maven compilation error, exact file + line)
- The fix
- How to verify

---

## Hitting the API after deploy

```bash
# Get the ALB URL from Terraform outputs
ALB=$(terraform -chdir=terraform output -raw alb_dns_name)

# List users (seeded with Alice + Bob)
curl $ALB/api/v1/admin/users

# Create a user
curl -X POST $ALB/api/v1/admin/users \
  -H "Content-Type: application/json" \
  -d '{"name":"Carol Dev","email":"carol@ids.com","role":"DEVELOPER"}'

# Health check
curl $ALB/api/v1/admin/users/health
```

---

## Cost estimate for this POC

Everything runs on the AWS free tier or minimal spend:

| Resource | Cost |
|----------|------|
| ECS Fargate (256 CPU / 512 MB, 1 task) | ~$7/month |
| ALB | ~$16/month |
| ECR (first 500 MB free) | $0 |
| CloudWatch logs (7-day retention) | <$1/month |
| Claude API (per pipeline run) | ~$0.01–$0.05 per run |

Tear down when done: `terraform -chdir=terraform destroy`
