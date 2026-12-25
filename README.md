# Payments API on AWS ECS Fargate

[![CI](https://github.com/ayaz013/ecs-fargate-payments-api/actions/workflows/ci.yml/badge.svg)](https://github.com/ayaz013/ecs-fargate-payments-api/actions/workflows/ci.yml)
![Terraform](https://img.shields.io/badge/Terraform-1.9-7B42BC?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-ECS_Fargate-FF9900?logo=amazonecs&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-green)

A small, production-style **payments API** packaged as a container and deployed to **AWS ECS Fargate** with **Terraform** and **GitHub Actions** (OIDC, no stored AWS keys). It includes CloudWatch alarms, a dashboard, a cost budget, autoscaling and automatic rollback. An **EKS track** with Kubernetes manifests is included for the same container.

> Learning project from my cloud platform roadmap. The API is a simplified illustration of multi-gateway routing, written from scratch; no real gateways are called and no employer code is used.

## Architecture

```mermaid
flowchart LR
    dev([git push]) --> ci[GitHub Actions CI<br/>ruff · pytest · docker build<br/>terraform validate · tflint · checkov]
    ci -->|manual Deploy, approval on 'dev'| oidc[OIDC → IAM role<br/>no long-lived keys]
    oidc --> ecr[(Amazon ECR<br/>scan on push, immutable tags)]
    oidc --> tf[terraform apply<br/>S3 state + DynamoDB lock]

    subgraph aws[AWS · ap-south-1]
      subgraph vpc[VPC 10.20.0.0/16 · 2 AZs]
        alb[Application Load Balancer<br/>HTTP, or HTTPS with ACM]
        subgraph ecs[ECS cluster · Fargate Spot]
          t1[api task]
          t2[api task]
        end
      end
      cw[CloudWatch<br/>logs · dashboard · alarms]
      sns[SNS email alerts]
      budget[AWS Budget]
    end

    users([clients]) --> alb --> t1 & t2
    ecr -. image .-> ecs
    tf --> vpc
    ecs --> cw --> sns
    budget --> sns
```

## What it shows

| Area | Implementation |
| --- | --- |
| Container | Multi-stage `python:3.12-slim` image, non-root user, read-only root filesystem, health check |
| Compute | ECS Fargate (Spot by default), rolling deploys, **deployment circuit breaker with rollback**, CPU target-tracking autoscaling 1 to 3 tasks |
| Networking | VPC across 2 AZs, public and private subnets, optional NAT gateway, locked default security group, VPC flow logs (rejected traffic), tasks reachable **only from the ALB** |
| Infrastructure as code | Terraform modules (`network`, `ecr`, `ecs_service`, `observability`), remote state in S3 with DynamoDB locking, `bootstrap` stack for state and OIDC |
| CI/CD | GitHub Actions: lint, tests, container smoke test, `terraform fmt/validate`, tflint, checkov on every push; manual deploy behind a GitHub environment approval; manual destroy with typed confirmation |
| Security | GitHub OIDC with a role scoped to this repo, IAM changes limited to `payments-api-*` roles, encrypted state bucket with TLS-only policy, ECR scanning, checkov policy-as-code |
| Observability | JSON access logs with request IDs, CloudWatch dashboard (traffic, 4xx/5xx, p50/p95/p99 latency, CPU/memory, slowest requests), alarms for 5xx, p95 latency, unhealthy targets and CPU, SNS email |
| Cost | Fargate Spot, no NAT by default, 14-day log retention, ECR lifecycle policy, AWS Budget alert on the `Project` tag |

## Repository layout

```
app/                    FastAPI service, tests, Dockerfile
infra/bootstrap/        One-time: S3 state bucket, DynamoDB lock table, GitHub OIDC deploy role
infra/modules/          network · ecr · ecs_service · observability
infra/envs/dev/         The dev environment that wires the modules together
k8s/                    EKS track: Deployment, Service, HPA, PDB, NetworkPolicy, ALB Ingress (kustomize)
.github/workflows/      ci.yml · deploy.yml · destroy.yml
```

## Run locally

```bash
cd app
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
pytest -q
uvicorn payments_api.main:app --app-dir src --port 8080
```

Or with Docker:

```bash
docker build -t payments-api app
docker run --rm -p 8080:8080 --read-only payments-api
```

### API

| Method | Path | Notes |
| --- | --- | --- |
| `GET` | `/healthz` | Load balancer health check |
| `GET` | `/version` | Deployed version (git SHA) and environment |
| `POST` | `/v1/payments` | Create a payment. Optional `Idempotency-Key` header; a replay returns the original payment with `200`, a different body with the same key returns `409` |
| `GET` | `/v1/payments/{id}` | Fetch a payment |
| `GET` | `/docs` | OpenAPI UI |

Routing rule: an explicit `gateway` wins, otherwise `INR` goes to `razorpay` and everything else to `stripe`. The amount `4000002` is always declined, for testing.

```bash
curl -s -X POST localhost:8080/v1/payments \
  -H 'content-type: application/json' -H 'Idempotency-Key: order-1001' \
  -d '{"amount_minor": 249900, "currency": "INR", "reference": "booking-1001"}'
```

## Deploy to your AWS account

> Creating these resources costs money. See [Cost](#cost) and destroy the stack when you finish practising.

**1. Bootstrap (once, from your machine with admin credentials)**

```bash
terraform -chdir=infra/bootstrap init
terraform -chdir=infra/bootstrap apply   # set -var create_github_oidc_provider=false if your account already has it
terraform -chdir=infra/bootstrap output
```

**2. Configure GitHub** (repository Settings)

- *Environments*: create `dev` and add yourself as a **required reviewer**.
- *Secrets and variables → Actions → Variables*:

| Variable | Value |
| --- | --- |
| `AWS_REGION` | `ap-south-1` |
| `AWS_ROLE_ARN` | `github_deploy_role_arn` output |
| `TF_STATE_BUCKET` | `state_bucket` output |
| `TF_LOCK_TABLE` | `lock_table` output |
| `ALERT_EMAIL` | where alarms and budget alerts go (confirm the SNS email) |

**3. Deploy**: Actions → *Deploy to AWS (dev)* → *Run workflow* → approve. The job pushes the image to ECR, runs `terraform plan` and `apply`, waits for ECS to be stable and smoke-tests `/healthz`. The URL is in the job summary.

**4. Destroy**: Actions → *Destroy AWS (dev)* → type `destroy-dev`. Then, if you are done for good, `terraform -chdir=infra/bootstrap destroy` (empty the state bucket first).

Deploying from your laptop works too: copy `infra/envs/dev/backend.hcl.example` to `backend.hcl`, then `terraform -chdir=infra/envs/dev init -backend-config=backend.hcl` and `apply -var image_tag=<tag>`.

## EKS track

The same image runs on Kubernetes with the manifests in `k8s/`: a restricted-PSS namespace, a non-root read-only Deployment spread across zones, Service, HPA (2 to 6 pods at 60% CPU), PodDisruptionBudget, NetworkPolicy and an ALB Ingress for the AWS Load Balancer Controller.

```bash
# after creating an EKS cluster and installing the AWS Load Balancer Controller
cd k8s && kustomize edit set image payments-api=<account-id>.dkr.ecr.ap-south-1.amazonaws.com/payments-api:<tag>
kubectl apply -k .
```

## Cost

Approximate, ap-south-1, dev stack left running all month (estimates, check the AWS Pricing Calculator):

| Item | USD / month |
| --- | --- |
| Application Load Balancer | ~17 to 20 |
| 1 Fargate Spot task (0.25 vCPU, 0.5 GB) | ~3 |
| CloudWatch logs, metrics, 4 alarms, dashboard | ~1 to 3 (the first 3 dashboards are free) |
| ECR, S3 state, DynamoDB lock | < 1 |
| NAT gateway (only if `enable_nat_gateway = true`) | +~35 |

Roughly **USD 1 per day**. A budget alert is created when `ALERT_EMAIL` is set (default limit USD 25).

## Hardening for production

Skipped on purpose to keep dev cheap; each is a checkov check excluded in [`.checkov.yaml`](.checkov.yaml):

- HTTPS only: set `certificate_arn` (HTTP then redirects to HTTPS on TLS 1.2+) and add AWS WAF
- Customer-managed KMS keys for logs, ECR, S3 and DynamoDB; 1-year log retention
- ALB access logs, S3 access logs and cross-region replication of state
- Private subnets with a NAT gateway or VPC endpoints for ECR, Logs and S3
- Tighter deploy role (resource-level permissions instead of service wildcards)
- Persist payments in DynamoDB instead of memory

## Roadmap

- [x] API, tests, container, CI
- [x] Terraform: VPC, ECR, ECS Fargate, ALB, autoscaling, CloudWatch, budget
- [x] GitHub Actions OIDC deploy with approval
- [ ] DynamoDB persistence and an SQS webhook queue
- [ ] Terraform for EKS and the AWS Load Balancer Controller
- [ ] Blue/green deploys with CodeDeploy
- [ ] OpenTelemetry traces to AWS X-Ray

## License

MIT
