# MedPharm ERP — End-to-End DevSecOps & Cloud Deployment Pipeline

A containerized microservices pharmacy and inventory management platform automated with a **9-stage Jenkins DevSecOps pipeline**, **SonarQube static code analysis & Quality Gates**, **Trivy container image vulnerability scanning**, **Docker Hub release management**, and **automated AWS EC2 deployment**.

---

## Architecture & Pipeline Flow

```text
GitHub (main)
   │
   ▼
[1. Checkout SCM]
   │
   ├──► [2. Build & Test Backend] ──► Maven (Java 17) builds user, product & order services
   ├──► [3. Build Frontend]       ──► Node.js 20 builds React production bundle (injected .env)
   │
   ▼
[4. SonarQube Static Analysis] ──► Scans 6.3k+ LOC (Java & TypeScript) with release versioning
   │
   ▼
[5. Quality Gate Enforcement]  ──► Webhook-driven gate (aborts pipeline on failure)
   │
   ▼
[6. Build & Trivy Image Scan]  ──► Builds 4 Docker images & scans OS packages for HIGH/CRITICAL CVEs
   │
   ▼
[7. Push to Docker Hub]        ──► Publishes immutable :1.0.<BUILD_NUMBER> & :1.0 tags
   │
   ▼
[8. Deploy to AWS EC2]         ──► SSH rollout via Docker Compose + remote image pruning
   │
   ▼
[9. Automated Health Check]    ──► Polls Nginx /health endpoint to verify live availability
```

---

## System Components

| Layer | Technology / Service | Details |
| :--- | :--- | :--- |
| **Frontend & Reverse Proxy** | React, TypeScript, Vite, Nginx | Single-page UI served behind Nginx reverse proxy with `/health` probe |
| **Backend Microservices** | Java 17, Spring Boot, Maven | `user-service` (8081), `product-service` (8082), `order-service` (8083) |
| **Database** | MongoDB Atlas | Managed cloud cluster (`medpharm-cluster`) with isolated service collections |
| **CI/CD Orchestration** | Jenkins (Declarative Pipeline) | 9-stage containerized build pipeline using Docker-in-Docker & persistent caches |
| **Code Quality (SAST)** | SonarQube Community Build | Automated static analysis across Java & TypeScript with webhook Quality Gates |
| **Container Security** | Aqua Trivy | Pre-push container OS vulnerability scanning (`HIGH` & `CRITICAL` severity) |
| **Container Registry** | Docker Hub (`shantanu1903`) | Multi-stage Alpine/slim images tagged per build (`1.0.<BUILD_NUMBER>`) |
| **Cloud & IaC** | AWS EC2, Docker Compose, Terraform | Automated SSH deployment on Ubuntu EC2 with Terraform infrastructure definitions |

---

## Key DevSecOps & Engineering Highlights

* **Zero Hardcoded Secrets:** All sensitive credentials—including Docker Hub tokens, EC2 SSH keys, SonarQube auth tokens, and `.env.production` configs—are injected at runtime via Jenkins Credentials Manager and wiped via shell `trap` handlers on exit.
* **Shift-Left Quality & Security Gates:** Enforces automated SonarQube Quality Gates (`0` new issues, `A` security rating across `6.3k` LOC) and Trivy image vulnerability scans before any artifact reaches Docker Hub or production.
* **Build Performance Optimization:** Persists Maven repositories (`.m2`), SonarQube scanner plugins/runtimes (`.sonar`), and Trivy vulnerability databases across pipeline runs, completing full multi-service builds, scans, and deployments in ~5–6 minutes.
* **Automated Release Hygiene:** Tags every build immutably (`1.0.<BUILD_NUMBER>`), verifies live service readiness via automated `/health` retries, and prunes dangling images on both the CI agent and remote EC2 host.

---

## Repository Structure

```text
medpharm-erp-devops/
├── app/
│   ├── frontend/          # React + TypeScript web application
│   ├── user-service/      # Spring Boot authentication & user microservice
│   ├── product-service/   # Spring Boot medicine catalog & stock microservice
│   └── order-service/     # Spring Boot order processing microservice
├── deployment/
│   ├── compose/           # Production Docker Compose stack for AWS EC2
│   ├── docker/            # Multi-stage Dockerfiles for all 4 services
│   ├── kubernetes/        # Kubernetes deployment & service manifests
│   ├── scripts/           # Operational & deployment helper scripts
│   └── terraform/         # AWS EC2 & Elastic IP infrastructure-as-code
├── Jenkinsfile            # 9-stage declarative DevSecOps CI/CD pipeline
└── sonar-project.properties
```

---

## Author

**Shantanu Ashok Lande**
* GitHub: [github.com/shantanu-lande](https://github.com/shantanu-lande)
* LinkedIn: [linkedin.com/in/shantanu-lande19](https://www.linkedin.com/in/shantanu-lande19/)
* Portfolio: [www.shantanulande.in](https://www.shantanulande.in)
