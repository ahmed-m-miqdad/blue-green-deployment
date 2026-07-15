# Blue-Green Deployment

A production-grade zero-downtime deployment system implementing the Blue-Green strategy. Two identical environments run simultaneously — traffic switches between them instantly with no downtime. Built with a security-first mindset: every deployment goes through Trivy CVE scanning, container runtime validation, health checks, and an automated smoke test before traffic ever switches. If anything fails, the system rolls back automatically.

## How It Works

```
                    ┌─────────────────────┐
                    │    Nginx Proxy       │
                    │   (Traffic Router)   │
                    └──────────┬──────────┘
                               │
              ┌────────────────┴─────────────────┐
              ▼                                   ▼
   ┌──────────────────┐               ┌──────────────────┐
   │   🔵 BLUE        │               │   🟢 GREEN        │
   │   App v1.0.0     │               │   App v2.0.0     │
   │   Port: 5001     │               │   Port: 5002     │
   └──────────────────┘               └──────────────────┘
         ACTIVE                            STANDBY
```

**Deployment flow:**
1. Blue is live, serving all traffic
2. New version deployed to Green
3. Trivy scans the new image for CRITICAL CVEs
4. Container runtime security checks run (non-root, no exposed secrets)
5. Health check confirms Green is responding
6. Nginx reloads and switches traffic to Green — zero downtime
7. Smoke test sends 10 requests to verify the switch
8. If smoke test fails → automatic rollback to Blue in seconds

## Security Layers

Built by a cybersecurity engineer — security gates run before every deployment:

- **Trivy CVE scan** — blocks deployments with CRITICAL vulnerabilities in the image
- **Non-root validation** — verifies the container runs as a non-root user
- **Secret exposure check** — scans compose config for exposed credentials
- **Health check gate** — new environment must respond before traffic switches
- **Smoke test** — 10 requests must all return 200 or rollback triggers automatically
- **Container hardening** — `cap_drop: ALL`, `no-new-privileges`, `read_only` filesystem, `tmpfs` for temp writes
- **Nginx security headers** — X-Frame-Options, X-Content-Type-Options, X-XSS-Protection, server_tokens off
- **Pinned base image** — Dockerfile uses SHA256 digest to prevent supply chain attacks

## Project Structure

```
blue-green-deployment/
├── app_v1/
│   ├── app.py              # Blue environment — v1.0.0
│   ├── requirements.txt
│   └── Dockerfile          # Hardened, non-root, pinned digest
├── app_v2/
│   ├── app.py              # Green environment — v2.0.0
│   ├── requirements.txt
│   └── Dockerfile
├── nginx/
│   └── nginx.conf          # Dynamically updated during deployment
├── scripts/
│   ├── deploy.sh           # Full deployment automation
│   ├── rollback.sh         # Instant traffic restoration
│   └── status.sh           # Show active environment
├── logs/
│   ├── .gitkeep
│   └── deployment_history.log  # Audit trail of every deployment
├── docker-compose.yml
├── .gitignore
└── README.md
```

## Quick Start

**1. Clone the repo**
```bash
git clone https://github.com/ahmed-m-miqdad/blue-green-deployment.git
cd blue-green-deployment
```

**2. Start both environments**
```bash
docker compose up -d
```

**3. Check current status**
```bash
bash scripts/status.sh
```

**4. Deploy new version (switch traffic)**
```bash
bash scripts/deploy.sh
```

**5. Rollback if needed**
```bash
bash scripts/rollback.sh
```

## Deployment Output Example

```
[2026-07-14 10:00:01] Starting Blue-Green deployment workflow...
[2026-07-14 10:00:01] Active environment: blue. Target environment: green.
[2026-07-14 10:00:05] Building Docker image for target (green_app)...
[2026-07-14 10:00:12] Running Trivy security scan on green_app:local...
[2026-07-14 10:00:18] SECURITY SUCCESS: No CRITICAL vulnerabilities detected by Trivy.
[2026-07-14 10:00:19] Starting container for green_app...
[2026-07-14 10:00:22] SECURITY SUCCESS: Container is running as non-root user (appuser).
[2026-07-14 10:00:22] SECURITY SUCCESS: No obvious sensitive credentials exposed in docker-compose.yml.
[2026-07-14 10:00:22] SUCCESS: Target environment is healthy and responding.
[2026-07-14 10:00:22] Switching Nginx traffic to green...
[2026-07-14 10:00:23] SUCCESS: Smoke test passed. All requests returned 200 OK.
[2026-07-14 10:00:23] Deployment successful! Active environment is now: green.
```

## Dockerfile Security Practices

```dockerfile
# Pinned to SHA digest — prevents unexpected base image changes
FROM python:3.10-slim@sha256:e5300dc...

# Non-root user
RUN useradd -m -U appuser && chown -R appuser:appuser /app
USER appuser
```

## Docker Compose Hardening

```yaml
security_opt:
  - no-new-privileges:true    # prevents privilege escalation
read_only: true               # read-only root filesystem
tmpfs:
  - /tmp:uid=1000,gid=1000   # writable temp only
cap_drop:
  - ALL                       # drop all Linux capabilities
```

## Requirements

- Docker
- Docker Compose
- curl
- Trivy (optional — skipped gracefully if not installed)

```bash
# Install Trivy
curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sudo sh -s -- -b /usr/local/bin v0.72.0
```

## Author

Ahmed M Miqdad — Cybersecurity Engineer & DevSecOps Practitioner

[github.com/ahmed-m-miqdad](https://github.com/ahmed-m-miqdad)