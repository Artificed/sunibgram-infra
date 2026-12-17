# sunibgram-infra

Production infrastructure for Sunibgram, a campus social platform with a Go API and a Next.js frontend. Terraform builds everything on AWS, the app runs with Docker Compose on a Graviton EC2 host, and GitHub Actions releases it through OIDC and SSM without SSH or stored AWS keys.

![Sunibgram on AWS](docs/architecture/aws.webp)

## How it works

Nginx handles HTTPS on the EC2 host and sends `/api` and `/ws` to the Go API and everything else to Next.js. The API keeps its data in PostgreSQL on RDS, which sits in private subnets with no route to the internet and only accepts connections from the app's security group. Users get media from CloudFront, which reads a private S3 bucket through Origin Access Control without going through the EC2 host.

| Layer | Tools |
|-------|-------|
| Cloud | AWS in `ap-southeast-3` (Jakarta) |
| Infrastructure as code | Terraform with remote state in S3 |
| Compute | EC2 on Graviton, Docker Compose, systemd |
| Data | RDS PostgreSQL, Redis, S3 and CloudFront for media |
| Edge | Nginx, Let's Encrypt through Certbot |
| CI/CD | GitHub Actions, OIDC, ECR, SSM Run Command |
| Secrets | SSM Parameter Store |

## Design decisions

- **Lean by design.** There's no NAT gateway, load balancer, Fargate or Secrets Manager to pay for around the clock. The app host runs in a public subnet with only ports 80 and 443 open, and RDS is the only thing in the private subnets.
- **No SSH.** Port 22 stays closed. Releases run through SSM Run Command, and the host is reached with Session Manager.
- **No stored AWS keys in CI.** GitHub Actions gets short-lived credentials through OIDC. The deploy role only trusts the `main` branch of the app repository, and all it can do is push images to ECR and send commands to the app host.
- **Secrets live in SSM Parameter Store.** Terraform fills in the values it knows, like the database host and bucket names. The JWT secret, SMTP password and API keys start as placeholders with `ignore_changes`, get set once with the AWS CLI, and Terraform leaves them alone after that. The host reads them with a policy scoped to `/sunibgram/prod/*`.
- **Immutable images.** Every image is tagged with its commit SHA. ECR refuses to overwrite a tag and scans each image on push.
- **Private media storage.** Both S3 buckets block public access, are encrypted and versioned, and drop old versions after 30 days. Public media goes out through CloudFront, and private files are shared with presigned URLs.
- **Nginx looks up its upstreams per request.** They are variables resolved through Docker's DNS at `127.0.0.11`, so Nginx starts even when the backend container isn't up yet.
- **TLS from the first boot.** `setup-tls.sh` starts Nginx with a throwaway self-signed certificate, gets the real one from Let's Encrypt over HTTP-01 and reloads Nginx. The Compose project name is pinned, so the script finds the certificate volume from any directory. After that the Certbot container checks every 12 hours, and its deploy hook reloads Nginx when the certificate is renewed.
- **ARM64 end to end.** Images are built for `linux/arm64`, and both the app host and the database run on Graviton.
- **Locked and versioned state.** Terraform keeps its state in an encrypted, versioned S3 bucket and locks it with S3's own lock files.

## Releases

![Release flow from GitHub Actions to EC2](docs/architecture/cicd.webp)

The [release workflow](https://github.com/fortino22/sunibgram/blob/main/.github/workflows/deploy.yml) lives in the app repository. A push to `main` builds only the services that changed, pushes them to ECR, runs [`deploy.sh`](scripts/deploy.sh) on the host through SSM and waits for the result.

The host pulls this repository for its scripts and Compose config, and gets the application itself only as images from ECR. When only one service changed, `deploy.sh` keeps the other one on the tag saved in `/etc/sunibgram/stack.env`, so the backend and frontend always run as a known pair.

[`rollback.sh`](scripts/rollback.sh) runs the same deploy with an earlier tag, for one service or both:

```bash
sudo BACKEND_TAG=abc1234 /opt/sunibgram-infra/scripts/rollback.sh
```

## Repo layout

```text
terraform/
├── bootstrap/           # S3 bucket for the Terraform state
├── envs/
│   ├── prod/            # Wires the modules together, plus SSM parameters and IAM policies
│   └── dev/             # Media buckets, CloudFront and an IAM user for local development
└── modules/
    ├── vpc/             # VPC, public and private subnets, internet gateway
    ├── ec2-app/         # App host, security group, instance role, Elastic IP
    ├── rds-postgres/    # PostgreSQL in the private subnets
    ├── ecr/             # Image repositories for the backend and frontend
    ├── media-storage/   # S3 buckets and CloudFront
    └── github-oidc/     # OIDC provider and the deploy role

deploy/
├── compose/             # Nginx, Go API, Next.js, Redis and Certbot
├── nginx/conf.d/        # TLS, reverse proxy and WebSockets
└── systemd/             # Starts the Compose stack on boot

scripts/
├── bootstrap-ec2.sh     # First boot: env files, ECR login, systemd unit
├── setup-tls.sh         # First Let's Encrypt certificate
├── fetch-ssm-env.sh     # Writes the env files from Parameter Store
├── deploy.sh            # Runs on every release
└── rollback.sh          # Deploys an earlier image tag
```

## Set it up

Needs Terraform 1.10 or newer and the AWS CLI with the Session Manager plugin.

```bash
export AWS_REGION=ap-southeast-3

terraform -chdir=terraform/bootstrap init
terraform -chdir=terraform/bootstrap apply

terraform -chdir=terraform/envs/prod init
terraform -chdir=terraform/envs/prod apply
```

Point the domain at the `app_public_ip` output, then set every parameter Terraform created with the value `TBD`:

```bash
aws ssm put-parameter --name /sunibgram/prod/backend/JWT_SECRET \
  --type SecureString --value '...' --overwrite
```

Open a session on the host:

```bash
aws ssm start-session \
  --target "$(terraform -chdir=terraform/envs/prod output -raw app_instance_id)"
```

The first boot runs there, with image tags that are already in ECR:

```bash
sudo git clone https://github.com/Artificed/sunibgram-infra.git /opt/sunibgram-infra

export LE_EMAIL=you@example.com BACKEND_TAG=abc1234 FRONTEND_TAG=abc1234
/opt/sunibgram-infra/scripts/bootstrap-ec2.sh
/opt/sunibgram-infra/scripts/setup-tls.sh
sudo systemctl start sunibgram
```

From then on, every push to `main` in the app repository is released automatically.

## Scaling path

The next steps as traffic grows, each one reversible:

1. Turn on Multi-AZ for RDS.
2. Put an Application Load Balancer in front of the app host and add a second host behind it.
3. Move TLS from Nginx and Certbot to ACM on the load balancer.
4. Move from Compose to ECS, on EC2 with Graviton or on Fargate.
