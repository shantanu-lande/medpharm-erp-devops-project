# MedPharm ERP — DevOps & DevSecOps Implementation

End-to-end containerization, Infrastructure-as-Code (Terraform), static code analysis (SonarQube), container OS vulnerability scanning (Trivy), and 9-stage Jenkins CI/CD automation for **MedPharm ERP**, a B2B pharmaceutical microservices platform deployed on **AWS EC2 (`ap-south-2`)**.

> **Attribution & Repository Scope:** The original MedPharm ERP application source code was developed by [Shubham Kalsait](https://github.com/shubhamkalsait/medpharm-erp). This repository contains my **DevOps, Cloud Infrastructure, Containerization, Security Scanning, and CI/CD Pipeline** implementation. Application source code is excluded from this repository and dynamically checked out into `app/` during Jenkins pipeline execution.

---

## Architecture & 9-Stage CI/CD Flow

```text
GitHub Repositories
 ├── medpharm-erp-devops-project (CI/CD, Dockerfiles, Compose, Terraform, K8s)
 └── medpharm-erp (Application source checked out dynamically into app/)
        │
        ▼
[1. Checkout] ──────────────────► Shallow multi-repo checkout of app source into app/
        │
        ├──► [2. Backend Build & Test] ──► Maven (Java 17) builds user, product & order services
        ├──► [3. Frontend Build]       ──► Node.js 20 Alpine builds React/Vite bundle (.env via trap)
        │
        ▼
[4. SonarQube Analysis] ────────► SAST scan across 6,300+ LOC (Java & TypeScript)
        │
        ▼
[5. Quality Gate] ──────────────► Webhook-enforced gate (aborts pipeline on failure)
        │
        ▼
[6. Docker Build & Trivy Scan] ─► Builds 4 single-stage runtime images + OS-package CVE scan (HIGH/CRITICAL)
        │
        ▼
[7. Push Docker Images] ────────► Pushes :1.0 and immutable :1.0.<BUILD_NUMBER> to Docker Hub
        │
        ▼
[8. Deploy to AWS EC2] ─────────► SSH rollout via Docker Compose + remote image prune
        │
        ▼
[9. Health Check] ──────────────► Remote retry check against Nginx /health endpoint
```

---

## System Architecture

### Application Services
| Service | Stack | Internal Port | Notes |
| :--- | :--- | :---: | :--- |
| **Frontend & Reverse Proxy** | React, TypeScript, Vite, Nginx | `80` (`3000` external) | Serves UI, proxies API traffic, exposes `/health` |
| **User Service** | Java 17, Spring Boot, Maven | `8081` | Connects to MongoDB Atlas (`users_db`) |
| **Product Service** | Java 17, Spring Boot, Maven | `8082` | Connects to MongoDB Atlas (`products_db`) |
| **Order Service** | Java 17, Spring Boot, Maven | `8083` | Connects to MongoDB Atlas (`orders_db`) |

### Published Container Images (Docker Hub — `shantanu1903`)
| Image Repository | Base Runtime | Purpose |
| :--- | :--- | :--- |
| `shantanu1903/medpharm-erp-frontend` | `node:20-alpine` → `nginx:alpine` | Nginx runtime serving the Jenkins-built React/Vite bundle |
| `shantanu1903/medpharm-erp-user-service` | `eclipse-temurin:17-jre` | Authentication & user profile microservice (`8081`) |
| `shantanu1903/medpharm-erp-product-service` | `eclipse-temurin:17-jre` | Pharmaceutical catalog & inventory microservice (`8082`) |
| `shantanu1903/medpharm-erp-order-service` | `eclipse-temurin:17-jre` | B2B order processing microservice (`8083`) |

### AWS Infrastructure (Terraform — `ap-south-2` Hyderabad)
* **Compute & Networking:** Ubuntu 24.04 LTS `t3.small` EC2 instance (`20 GB gp3`), Elastic IP, custom VPC (`10.0.0.0/16`), public subnet (`10.0.1.0/24`), private subnet (`10.0.2.0/24`, isolated without NAT gateway), Internet Gateway, and public route table.
* **Security Group:** Restricts SSH (`22`) to `my_ip`, and permits HTTP (`80`), HTTPS (`443`), and application traffic (`3000`).
* **Production Runtime:** Docker Engine & Docker Compose v2 running at `/home/ubuntu/medpharm-erp-devops/deployment/compose` with environment-injected MongoDB Atlas URIs and JWT secrets.

### DevSecOps & CI/CD Tooling
* **Jenkins Declarative Pipeline:** Parameterized multi-repository checkout (`APP_REPO_URL`, `APP_REPO_BRANCH`), persistent Maven (`.m2`) and SonarScanner (`.sonar`) caches, and post-build image cleanup (`7m 12s` verified end-to-end execution in Build #32).
* **SonarQube & Quality Gate:** Static analysis across `6,300+` lines of Java and TypeScript code with `waitForQualityGate(abortPipeline: true)` (`0` new issues, `A` security rating verified).
* **Trivy Container Scanning:** Scans built container images for `HIGH` and `CRITICAL` OS-package vulnerabilities (`--scanners vuln --pkg-types os --skip-db-update`) using a persistent trivy-cache Docker named volume with automatic initial DB seeding.
* **Secret Management:** No hardcoded deployment credentials in this DevOps repository; Docker Hub tokens, EC2 SSH keys, EC2 host IP, SonarQube tokens, and `.env.production` are injected via **Jenkins Credentials Manager** and wiped with POSIX `trap` handlers.
* **Kubernetes Manifests:** Production-structured manifests (`deployment/kubernetes/`) prepared for namespace, ConfigMap, Secret template, Deployments, Services, and Ingress (not yet deployed to a live cluster).

---

## Repository Structure

```text
medpharm-erp-devops-project/
├── deployment/
│   ├── compose/
│   │   └── docker-compose.yml          # Production multi-container stack for EC2
│   ├── docker/
│   │   ├── frontend.Dockerfile         # Multi-stage Node build + Nginx runtime
│   │   ├── order-service.Dockerfile    # Single-stage Java 17 JRE runtime image
│   │   ├── product-service.Dockerfile  # Single-stage Java 17 JRE runtime image
│   │   └── user-service.Dockerfile     # Single-stage Java 17 JRE runtime image
│   ├── kubernetes/                     # Kubernetes manifests (00-namespace through 07-ingress)
│   ├── sonarqube/
│   │   └── docker-compose.yml          # Local SonarQube + PostgreSQL stack (env-parameterized)
│   └── terraform/                      # AWS VPC, EC2, Security Group & Elastic IP IaC
├── .gitignore                          # Excludes /app/, .env*, Terraform state & secrets
├── Jenkinsfile                         # 9-stage multi-repo DevSecOps CI/CD pipeline
├── README.md                           # Architecture & implementation documentation
└── sonar-project.properties            # SonarQube multi-module Java & TypeScript config
```

---

## Local Setup & Prerequisites

1. **Jenkins Credentials Required:**
   * `dockerhub-credentials` (Username & Password / Access Token)
   * `ec2-ssh-key` (Secret file — `.pem` private key)
   * `ec2-host` (Secret text — target EC2 public IP or hostname)
   * `frontend-env-production` (Secret file — frontend production `.env`)
   * `SonarQube` server configuration & authentication token
2. **Local SonarQube Stack (`deployment/sonarqube/docker-compose.yml`):**
   * Export `SONAR_DB_PASSWORD` in your environment or local `.env` file before starting `docker compose up -d`.
3. **Terraform Provisioning (`deployment/terraform/`):**
   * Copy `terraform.tfvars.example` to `terraform.tfvars` and set `my_ip = "<YOUR_IP>/32"` before running `terraform init` and `terraform apply`.

---

## Author

**Shantanu Ashok Lande**
* GitHub: [github.com/shantanu-lande](https://github.com/shantanu-lande)
* LinkedIn: [linkedin.com/in/shantanu-lande19](https://www.linkedin.com/in/shantanu-lande19/)
* Portfolio: [www.shantanulande.in](https://www.shantanulande.in)
