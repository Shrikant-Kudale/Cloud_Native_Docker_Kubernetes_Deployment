# Day 26 — Serverless Containers: AWS ECS Fargate, Google Cloud Run & Azure Container Apps

**Date:** 2026-02-26

## Objective
Run containers with zero node management: Terraform for ECS Fargate (ALB + autoscaling in private subnets), Cloud Run (service + VPC connector) and Azure Container Apps (KEDA-based scaling).

## Architecture deep-dive
| Platform | Unit | Scaling | Networking | Billing |
|---|---|---|---|---|
| ECS Fargate | Task (1+ containers) in a Service | Application Auto Scaling (target tracking on CPU/ALB req-per-target) | `awsvpc` ENI per task, private subnets + ALB | vCPU/GB-second while running |
| Cloud Run | Revision (request-based) | per-request concurrency, scale to zero | public HTTPS by default; Direct VPC egress / connector for private resources; ingress internal | per 100ms of request time (or instance-based) |
| Azure Container Apps | Container App in Environment | KEDA (HTTP, queue, cron), scale to zero | VNet-integrated environment, internal ingress | vCPU/GB-second |

- **Fargate task definition**: CPU/memory sizes are fixed combos; execution role (pull image, write logs, read secrets) vs task role (app AWS permissions); `readonlyRootFilesystem`, `awslogs`, health checks, `secrets` from SSM/Secrets Manager.
- **Deployments:** ECS rolling with `deployment_circuit_breaker` (auto-rollback) or CodeDeploy blue/green; Cloud Run revisions with traffic splits & tags; ACA revision modes (single/multiple).
- **When serverless containers fit:** spiky, stateless HTTP/queue workloads, small teams. **When not:** GPU, daemonsets, privileged, ultra-low latency cold-start sensitive, very steady heavy loads (cheaper on reserved nodes).

## Files
`app/` (sample service), `ecs-fargate/{main,variables,outputs}.tf`, `ecs-fargate/task-definition.json`, `cloud-run/main.tf`, `cloud-run/service.yaml`, `azure-container-apps/main.tf`

## CLI cheat-sheet
```bash
aws ecs list-services --cluster prod ; aws ecs describe-services --cluster prod --services api
aws ecs execute-command --cluster prod --task <id> --container api --interactive --command "/bin/sh"
aws logs tail /ecs/api --follow
gcloud run deploy api --image=us-docker.pkg.dev/proj/repo/api:1.0 --region us-central1 --min-instances=1 --max-instances=50
gcloud run services update-traffic api --to-revisions=api-00002=10,api-00001=90
az containerapp revision list -n api -g prod-rg -o table
az containerapp logs show -n api -g prod-rg --follow
```

## Real-world production use cases
1. **Startup APIs** — no cluster ops; Cloud Run scales to zero between spikes.
2. **Queue consumers** — ECS Fargate service scaled on SQS backlog via Application Auto Scaling.
3. **Internal tools** — Azure Container Apps with internal ingress inside a VNet.

## Security & performance trade-offs
- Cold starts (100 ms-several s): keep `min-instances` ≥1 for latency-sensitive paths; slim images.
- Fargate costs ~20-40% more than EC2 for steady load; use Fargate Spot for tolerant workloads and Savings Plans.
- No host access: debugging via ECS Exec / logs only; enable audit logging for exec.
- Least-privilege roles per service; private subnets with VPC endpoints for ECR/S3/CloudWatch avoids NAT costs.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Fargate task `CannotPullContainerError` | route to ECR (NAT or VPC endpoints), execution role perms |
| Tasks flap `unhealthy` | ALB health-check path/port, `startPeriod`, security group from ALB to task |
| Cloud Run `Container failed to start` | must listen on `$PORT` on 0.0.0.0, check startup probe |
| ACA revision `Provisioning failed` | image pull identity/registry creds, subnet size (/23 minimum for workload profiles) |
