# 🚀 Terraform AWS ECS Fargate Infrastructure

This repository manages infrastructure provisioning using **Terraform** for a **production-ready AWS environment**. It includes modularized configurations for:

* 🌐 **VPC & Networking**
* 🖥️ **EC2 (Jenkins + SonarQube)**
* 🗃️ **RDS (PostgreSQL)**
* 🚢 **ECS Fargate Services**
* 🧩 **Reusable Modules (ALB, DNS, Redis, VPC, etc.)**
* 📊 **CloudWatch Monitoring + SNS Alerts**

---

## 📦 Project Structure

```bash
Terraform-AWS-Infrastructure/
├── .gitignore                # Ignore Terraform secrets/state/IDE junk
├── README.md                 # Documentation
├── jenkinsfile.groovy        # Jenkins pipeline for CI/CD
├── env/                      # Environment-specific configs
│   ├── release/              # Production environment
│   ├── staging/              # Staging environment
│   └── shared-jenkins/       # Jenkins infrastructure
├── modules/                  # Reusable Terraform modules
│   ├── alb/                  # ALB, listeners, target groups
│   ├── ecs/                  # ECS Fargate services
│   ├── jenkins_ec2/          # Jenkins & SonarQube EC2 setup
│   ├── rds/                  # PostgreSQL DB
│   ├── redis/                # ElastiCache Redis
│   ├── vpc/                  # VPC, subnets, NAT/IGW
│   └── dns/                  # Route53 DNS records
```

---

## ✅ Features

* 🌐 **VPC** with **3 Public + 3 Private Subnets** across AZs
* 📅 **NAT Gateway**, **Internet Gateway**, **Route Tables**
* ☁️ **S3 Remote State** + **DynamoDB State Lock**
* 🔐 Secure via `.gitignore` (no secrets/creds committed)
* ⚙️ Modularized for reuse and scaling
* 🧪 Supports **selective module execution** with `-target`

---

## 🛠️ Prerequisites

1. Install **Terraform v1.7+** → [Download](https://developer.hashicorp.com/terraform/downloads)
2. Install **AWS CLI** and configure credentials:

   ```bash
   aws configure
   ```
3. Ensure:

   * **S3 bucket** exists for state storage
   * **DynamoDB table** exists for state locking
   * Proper **IAM permissions** for Terraform

---

## 🚀 Usage Guide

### 1️⃣ Clone Repo

```bash
git clone git@github.com:exampleorg/Terraform-AWS-Infrastructure.git
cd Terraform-AWS-Infrastructure
```

### 2️⃣ Choose Environment

```bash
cd envs/staging   # or release/shared-jenkins
```

### 3️⃣ Initialize Terraform

```bash
terraform init
```

### 4️⃣ Validate

```bash
terraform validate
```

### 5️⃣ Plan

```bash
terraform plan -var-file="terraform.tfvars"
```

### 6️⃣ Apply

```bash
terraform apply -var-file="terraform.tfvars"
```

Confirm with `yes`.

---

## 🎯 Selective Module Deployment

```bash
terraform apply -target=module.jenkins_ec2
terraform apply -target=module.rds
terraform apply -target=module.ecs
```

---

## 🌐 VPC Setup Details

Provisioned using `module.vpc`.

| Resource         | Details                                     |
| ---------------- | ------------------------------------------- |
| VPC CIDR         | `10.0.0.0/16`                               |
| Public Subnets   | `10.0.1.0/24`, `10.0.2.0/24`, `10.0.3.0/24` |
| Private Subnets  | `10.0.4.0/24`, `10.0.5.0/24`, `10.0.6.0/24` |
| AZs              | `ap-south-1a`, `ap-south-1b`, `ap-south-1c` |
| Internet Gateway | ✅ Created                                  |
| NAT Gateway      | ✅ 1 (in public subnet 0)                   |
| Route Tables     | ✅ Public + Private                         |

**Naming Convention:**

* `ExampleCorp-public-ap-south-1a`
* `ExampleCorp-private-ap-south-1b` etc.

---

## 🚀 Jenkins EC2 with HTTPS (NGINX + Certbot)

This module provisions a secure **Jenkins + SonarQube CI/CD setup** with **NGINX reverse proxy** and **Let’s Encrypt SSL**.

* 🖥️ Ubuntu 22.04 EC2
* 🔧 Jenkins (apt install)
* 🐳 SonarQube (Docker)
* 🌐 NGINX reverse proxy (80/443)
* 🔐 SSL via Certbot (auto-renewed)
* 📎 Route53 DNS automation

Access:

* Jenkins → [https://jenkins.examplecorp.com](https://jenkins.examplecorp.com)
* SonarQube → [https://sonarqube.examplecorp.com](https://sonarqube.examplecorp.com)

---

## 🗃️ RDS PostgreSQL with CloudWatch Monitoring

Provisioned via `module.rds`.

* Secrets in **AWS Secrets Manager**
* **Enhanced Monitoring** & **Performance Insights**
* **Backups (7 days)**
* **CloudWatch Alarms** + **SNS Alerts**

Example secret usage:

```hcl
data "aws_secretsmanager_secret_version" "rds" {}
locals {
  db_credentials = jsondecode(data.aws_secretsmanager_secret_version.rds.secret_string)
}
username = local.db_credentials["username"]
password = local.db_credentials["password"]
```

---

## 🚢 ECS Fargate Services

Deployed via `module.ecs` with **ALB + Route53 routing**.

| Service              | Port | Domain                        | Health Path  |
| -------------------- | ---- | ----------------------------  | ------------ |
| server-backend       | 8084 | server-api.examplecorp.com        | /api/health/ |
| server-frontend      | 8083 | server.examplecorp.com            | /            |
| imageviewer-frontend | 8081 | imageviewer.examplecorp.com       | /            |
| sts-frontend         | 8082 | teleradiology.examplecorp.com     | /            |
| sts-backend          | 8000 | teleradiology-api.examplecorp.com | /api/health/ |
| redis                | 6379 |       for internal            |              |
| sts-celery-worker    | 3000 |       for internal            |              |


---

## 🛠️ Jenkins CI/CD

Pipeline (`jenkinsfile.groovy`) automates:

* Code pull
* SonarQube scan
* Trivy image scan
* Docker build + push (ECR)
* ECS deployment (`aws ecs update-service`)
* Workspace cleaning stage

---

## ✅ Deployed DNS Endpoints

| Service         | URL                                                                                  |
| --------------- | ------------------------------------------------------------------------------------ |
| Jenkins         | [https://jenkins.examplecorp.com](https://jenkins.examplecorp.com)           |
| SonarQube       | [https://sonarqube.examplecorp.com](https://sonarqube.examplecorp.com)       |
| Server Frontend | [https://server.examplecorp.com](https://server.examplecorp.com)                             |
| Server Backend  | [https://server-api.examplecorp.com](https://server-api.examplecorp.com)                     |
| STS Frontend    | [https://teleradiology.examplecorp.com](https://teleradiology.examplecorp.com)               |
| STS Backend     | [https://teleradiology-api.examplecorp.com](https://teleradiology-api.examplecorp.com)       |
| ImageViewer     | [https://imageviewer.examplecorp.com](https://imageviewer.examplecorp.com)                   |

---

## 📊 Monitoring & Alerts

* **CloudWatch** (CPU, Memory, Latency, Storage)
* **SNS** → Alerts sent to `alerts@examplecorp.com`
* **RDS Performance Insights** enabled

---

## 📣 Maintainer

👩‍💻 **Jane Doe @ ExampleCorp**
📅 **Last Updated:** APR 21, 2026

---