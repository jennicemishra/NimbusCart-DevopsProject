# 🛒 NimbusCart Dashboard

> **Enterprise-grade, cloud-native product catalog engine**  
> `Status: Stable` | `AWS: 3-Tier VPC` | `IaC: Terraform` | `Container: Docker`

---

## ⚡ Executive Summary

NimbusCart demonstrates an enterprise-isolated **Three-Tier AWS Architecture** provisioned end-to-end via Infrastructure-as-Code.

* **Web Tier:** Nginx reverse proxy running on Ubuntu 26.04 LTS (Public Subnet) serving static assets and forwarding API traffic.
* **App Tier:** Containerized Node.js/Express service isolated in a Private Subnet (outbound internet via NAT Gateway).
* **Data Tier:** Multi-AZ AWS RDS MySQL 8.0 cluster housed in a dedicated, peered Data VPC.

---

## 🧰 Tech Matrix

| Domain | Stack Component |
| :--- | :--- |
| **Client UI** | HTML5, Vanilla JS, Tailwind CSS |
| **Application Layer** | Node.js, Express, MySQL2 Driver |
| **Data Engine** | Amazon RDS (MySQL 8.0 Engine) |
| **Container Engine** | Docker, AWS Elastic Container Registry (ECR) |
| **Provisioning** | HashiCorp Terraform |

---

## 🕹️ Quickstart Guide

### 📍 Local Development Setup

Spin up the local MySQL, Node API, and static frontend containers:

```bash
# 1. Build and start services in background
docker compose up --build -d

# 2. View backend application streams
docker compose logs -f api

# 3. Teardown local cluster
docker compose down
