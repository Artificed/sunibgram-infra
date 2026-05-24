# sunibgram-infra

Production infrastructure for [Sunibgram](https://sunibgram.com), a social media app. Terraform-managed AWS, single-host Docker Compose runtime, GitHub Actions CI/CD over OIDC.

Designed as a lean, production-oriented AWS deployment: single-host Docker Compose runtime, private RDS, S3/CloudFront media delivery, no NAT gateway, no ALB, and no Fargate/EKS overhead. ARM/Graviton end to end.

## Stack

- **Cloud:** AWS (`ap-southeast-3` / Jakarta)
- **IaC:** Terraform with S3 remote state
- **Compute:** EC2, Docker Compose
- **Data:** RDS Postgres (single-AZ, private subnet), S3 + CloudFront for media
- **Edge:** Nginx in-container, Let's Encrypt via certbot (webroot + auto-renew)
- **CI/CD:** GitHub Actions → ECR → SSM Run Command → `deploy.sh` on host
- **Secrets:** SSM Parameter Store (SecureString), fetched by the host and injected into containers at start

## Architecture

```mermaid
flowchart LR
  user([User])

  subgraph aws[AWS ap-southeast-3]
    subgraph vpc[VPC 10.0.0.0/16]
      direction LR

      subgraph pub[Public subnet]
        subgraph ec2[EC2]
          direction LR

          nginx[Nginx + certbot]
          frontend[Next.js]
          backend[Go API]
          redis[(Redis)]
          ops[Host scripts]
        end
      end

      subgraph priv[Private subnets]
        rds[(RDS Postgres)]
      end
    end

    cf[CloudFront]
    s3[(Private S3 media bucket)]
    ssm[SSM Parameter Store]
    ecr[(ECR)]
  end

  user -->|HTTPS| nginx
  user -.->|read media| cf

  nginx --> frontend
  nginx --> backend
  backend --> redis
  backend --> rds
  backend -->|upload media| s3
  cf --> s3
  ops -.->|fetch reads config/secrets| ssm
  ops -.->|writes backend.env| backend
  ops -.->|deploy pulls images| ecr
```

Everything app-facing runs in a single EC2 instance. The private subnets exist only for RDS; no NAT gateway, so nothing in them needs egress. CloudFront fronts the media bucket so media delivery does not go through the EC2 box.

## CI/CD

```mermaid
sequenceDiagram
  participant Dev
  participant GH as GitHub Actions
  participant IAM as AWS IAM
  participant ECR
  participant SSM as SSM Run Command
  participant EC2

  Dev->>GH: push to main
  GH->>GH: paths-filter (backend/frontend)
  GH->>IAM: AssumeRoleWithWebIdentity (OIDC)
  GH->>ECR: build images, push changed with SHA tags
  GH->>SSM: SendCommand(deploy.sh BACKEND_TAG=… FRONTEND_TAG=…)
  Note over GH,SSM: only changed services get a new tag. Unchanged services reuse tags from /etc/sunibgram/stack.env
  SSM->>EC2: exec on instance
  EC2->>EC2: git pull infra deploy config
  EC2->>ECR: docker compose pull resolved image tags
  EC2->>EC2: systemctl restart sunibgram.service
  GH->>SSM: poll until Success/Failed
```

The EC2 host pulls the infra repo only for deployment scripts and Compose/runtime config; application code is deployed as immutable ECR images.

No static AWS keys in GitHub; the deploy role is assumed via OIDC, scoped to `repo:fortino22/sunibgram:ref:refs/heads/main`. Tags are immutable per-SHA (no `:latest`). When only one service changes, the workflow forwards only that tag and `deploy.sh` reuses the previously deployed tag from `/etc/sunibgram/stack.env` for the unchanged service, so the running stack is always a coherent pair.

## Layout

```
terraform/
  bootstrap/              # one-time S3 backend for tfstate
  modules/
    vpc/                  # VPC, subnets, IGW (no NAT)
    ec2-app/              # EC2 + SG + IAM instance role + user_data
    rds-postgres/         # single-AZ Postgres in private subnets
    ecr/                  # immutable repos: backend, frontend
    media-storage/        # S3 (media + private) + CloudFront
    github-oidc/          # OIDC provider + repo-scoped deploy role
  envs/
    prod/                 # wires modules + SSM parameters
    dev/                  # reserved for future isolated dev environment

deploy/
  compose/docker-compose.yml   # redis, backend, frontend, nginx, certbot
  nginx/conf.d/                # TLS + reverse proxy
  systemd/sunibgram.service    # boots compose stack on host

scripts/
  bootstrap-ec2.sh        # first-boot setup (clone, fetch env, TLS)
  fetch-ssm-env.sh        # SSM -> /etc/sunibgram/backend.env
  setup-tls.sh            # dummy cert -> nginx up -> certbot -> real cert
  deploy.sh               # called by SSM on every CI/CD run
  rollback.sh             # re-pin previous image SHA
```

## Design notes

A few choices worth calling out, since they're the non-obvious parts:

- **No NAT gateway.** The app host runs in a public subnet with only HTTP/HTTPS exposed, while RDS stays private. This avoids an always-on NAT cost until private app compute or ECS/Fargate is justified.
- **SSM Parameter Store instead of Secrets Manager.** Free tier covers what we need. The EC2 role has a narrow `GetParameter*` policy scoped to `/sunibgram/prod/*`.
- **Two SSM blocks, `_managed` vs `_unmanaged`.** Managed params (DB host, S3 bucket names) are owned by Terraform. Unmanaged params (JWT secret, SMTP password, etc.) are declared with `value = "TBD"` and `lifecycle { ignore_changes = [value] }` so the real secret is set out-of-band via `aws ssm put-parameter` and Terraform won't clobber it.
- **Nginx variable upstreams + `resolver 127.0.0.11`.** Without this, Nginx eagerly resolves `backend:8080` at startup; if the backend container isn't up yet, Nginx crash-loops. Variable upstreams defer DNS to request time.
- **Dummy self-signed cert at bootstrap.** Let's Encrypt HTTP-01 needs Nginx already serving on :80, but Nginx config references certs that don't exist yet. The bootstrap generates a throwaway self-signed cert so Nginx can start, then certbot replaces it.
- **`name: sunibgram` in compose.** Pins the project name so `setup-tls.sh` can reference volumes as `sunibgram_certbot_certs` regardless of the directory it's run from.
- **certbot deploy-hook over docker.sock.** On successful renewal, certbot signals Nginx with `docker kill -s HUP sunibgram-nginx-1`, no orchestrator needed. This is accepted for the single-host Phase 1 setup, but would be replaced by ACM/ALB or host-level certificate management in a multi-host architecture.

## Deploying

Terraform from local, app deploys via CI:

```bash
# one-time
terraform -chdir=terraform/bootstrap apply
terraform -chdir=terraform/envs/prod apply

# fill secrets (one per unmanaged param)
aws ssm put-parameter --name /sunibgram/prod/backend/JWT_SECRET \
  --type SecureString --value '…' --overwrite

# first boot on the EC2 box, then it's hands-off
sudo bash /opt/sunibgram-infra/scripts/bootstrap-ec2.sh
```

After that, `git push origin main` in the app repo triggers build → push → SSM deploy.

## Trade-offs

Single-host means no zero-downtime deploy and no HA. That's the right call at this scale; the next step up (ALB + ASG, or Fargate) adds always-on infrastructure cost before the app has traffic that justifies it. The path forward is documented but not built:

1. Promote RDS to Multi-AZ.
2. Add an ALB and put the EC2 (or two) behind a target group.
3. Move nginx/certbot off the box; let ACM + ALB handle TLS.
4. Swap Compose for ECS on EC2 (keep Graviton) or Fargate.

Each step is independent and reversible.
