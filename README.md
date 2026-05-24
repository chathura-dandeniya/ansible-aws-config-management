# Automated Server Configuration Management on AWS
### Using Terraform and Ansible — Production-Grade DevOps Project

![AWS](https://img.shields.io/badge/AWS-EC2-orange?logo=amazonaws)
![Terraform](https://img.shields.io/badge/Terraform-v1.x-purple?logo=terraform)
![Ansible](https://img.shields.io/badge/Ansible-Configuration_Management-red?logo=ansible)
![Nginx](https://img.shields.io/badge/Nginx-Web_Server-green?logo=nginx)

---

## Table of Contents

- [Project Overview](#project-overview)
- [Problem Statement](#problem-statement)
- [Architecture](#architecture)
- [What Makes This Production-Grade](#what-makes-this-production-grade)
- [Technology Stack](#technology-stack)
- [Project Structure](#project-structure)
- [Prerequisites](#prerequisites)
- [Getting Started](#getting-started)
  - [1. Bootstrap Remote State Infrastructure](#1-bootstrap-remote-state-infrastructure)
  - [2. Provision EC2 Infrastructure](#2-provision-ec2-infrastructure)
  - [3. Configure Dynamic Inventory](#3-configure-dynamic-inventory)
  - [4. Run Ansible Playbooks](#4-run-ansible-playbooks)
- [Terraform Design Decisions](#terraform-design-decisions)
- [Ansible Design Decisions](#ansible-design-decisions)
- [Idempotency Demonstration](#idempotency-demonstration)
- [Security Considerations](#security-considerations)
- [Cleanup](#cleanup)
- [Key Learnings](#key-learnings)

---

## Project Overview

This project implements fully automated server configuration management for a fictional SaaS company, **CloudArc**, using Terraform and Ansible on AWS.

The goal is to replace manual, inconsistent server setup with repeatable, scalable automation — the same approach used by DevOps teams managing infrastructure at scale.

**What this project delivers:**
- Two EC2 instances provisioned consistently via Terraform
- Configuration applied identically across all servers via Ansible
- A web application deployed without any manual SSH work
- Safe re-runs guaranteed through Ansible's idempotent design
- Remote Terraform state with locking — no local state files

---

## Problem Statement

CloudArc's engineering team was facing serious operational challenges as their backend infrastructure grew:

- Servers configured manually after launch
- Each engineer set up servers slightly differently
- No consistency across environments
- Error-prone during updates and maintenance
- Configuration drift causing outages and security gaps

**The solution:** Adopt infrastructure as code (Terraform) and configuration management (Ansible) so every server is configured the same way, every time, using version-controlled code.

---

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Local Machine                        │
│                                                         │
│   ┌─────────────┐         ┌─────────────────────────┐  │
│   │  Terraform  │────────▶│  AWS S3 Remote State    │  │
│   │  (IaC)      │         │  + State Lock File      │  │
│   └─────────────┘         └─────────────────────────┘  │
│          │                                              │
│          ▼                                              │
│   ┌─────────────┐                                       │
│   │   Ansible   │                                       │
│   │  (Control)  │                                       │
│   └──────┬──────┘                                       │
└──────────┼──────────────────────────────────────────────┘
           │ SSH (Dynamic Inventory via AWS Tags)
           │
    ┌──────┴──────────────────────────┐
    │              AWS VPC            │
    │                                 │
    │  ┌────────────────────────┐    │
    │  │  Security Group        │    │
    │  │  - SSH: My IP only     │    │
    │  │  - HTTP: 0.0.0.0/0    │    │
    │  └────────────────────────┘    │
    │                                 │
    │  ┌──────────────┐  ┌─────────────────┐  │
    │  │ EC2 Instance │  │  EC2 Instance   │  │
    │  │    Node 1    │  │     Node 2      │  │
    │  │ (Nginx+App)  │  │  (Nginx+App)   │  │
    │  └──────────────┘  └─────────────────┘  │
    └──────────────────────────────────────────┘
```

**Flow:**
1. Terraform bootstraps the S3 remote state bucket
2. Terraform provisions EC2 instances with identifying AWS tags
3. Ansible dynamic inventory discovers instances via tags — no hardcoded IPs
4. Ansible applies roles: base OS configuration, then Nginx installation and web app deployment

---

## What Makes This Production-Grade

This project goes significantly beyond a standard tutorial implementation. Here is what was upgraded at each layer:

### Terraform Upgrades

| Tutorial Approach | This Project |
|---|---|
| Local `terraform.tfstate` | Remote state in S3 with encryption |
| No state locking | Native S3 lock file (`use_lockfile = true`) |
| Hardcoded values | Variable-driven with validation blocks |
| `count = 2` hardcoded | `var.instance_count` controlled |
| Secrets in `main.tf` | `backend.hcl` kept out of version control |
| No bucket hardening | Versioning + public access blocked + AES256 encryption |
| No bootstrap separation | Dedicated `bootstrap/` folder for state infrastructure |
| SSH open to world `0.0.0.0/0` | SSH restricted to deployer's IP via `var.my_ip_cidr` |
| No tagging strategy | Full tagging: Name, Environment, Role, Project, ManagedBy |
| No outputs | Structured outputs: IPs, IDs, SSH connection strings |

### Ansible Upgrades

| Tutorial Approach | This Project |
|---|---|
| Static `inventory.ini` with hardcoded IPs | Dynamic inventory via `aws_ec2` plugin |
| Single flat playbook | Structured roles: `base` and `nginx` |
| No variable management | `group_vars` with environment-specific variables |
| Plain HTML file copied | Jinja2 templates rendering per-server data dynamically |
| No handlers | Handler-driven Nginx restarts on config change |
| No OS hardening | Base role installs UFW, sets timezone, enables unattended upgrades |

---

## Technology Stack

| Tool | Purpose |
|---|---|
| **Terraform** | Infrastructure as Code — provision AWS resources |
| **Amazon EC2** | Virtual servers running Ubuntu 22.04 |
| **Amazon S3** | Remote Terraform state storage |
| **Amazon VPC + Security Groups** | Network isolation and access control |
| **Ansible** | Configuration management and app deployment |
| **Ansible Roles** | Modular, reusable configuration units |
| **Ansible Dynamic Inventory** | Auto-discovers EC2 instances via AWS tags |
| **Jinja2 Templates** | Server-aware dynamic configuration files |
| **Nginx** | Web server deployed and managed by Ansible |

---

## Project Structure

```
ansible-aws-config-management/
│
├── terraform/
│   ├── bootstrap/              # One-time bootstrap for remote state
│   │   └── main.tf             # Creates S3 bucket with hardening
│   ├── main.tf                 # EC2, security group, key pair
│   ├── variables.tf            # All variables with validation
│   ├── outputs.tf              # Public IPs, instance IDs, SSH strings
│   ├── terraform.tfvars        # Variable values (gitignored)
│   └── backend.hcl             # S3 backend config (gitignored)
│
├── ansible/
│   ├── roles/
│   │   ├── base/               # OS hardening role
│   │   │   └── tasks/
│   │   │       └── main.yml    # apt update, essential packages, timezone
│   │   └── nginx/              # Web server role
│   │       ├── tasks/
│   │       │   └── main.yml    # Install, configure, deploy app
│   │       ├── handlers/
│   │       │   └── main.yml    # Restart Nginx on config change
│   │       └── templates/
│   │           ├── nginx.conf.j2     # Nginx server block template
│   │           └── index.html.j2    # Web app template (per-server dynamic)
│   ├── group_vars/
│   │   ├── all/
│   │   │   ├── vars.yml        # Shared variables
│   │   │   └── vault.yml       # Encrypted secrets (Ansible Vault ready)
│   │   └── webservers/         # Group-specific variable overrides
│   ├── host_vars/              # Per-host variable overrides
│   ├── inventory.aws_ec2.yml   # Dynamic inventory — discovers via AWS tags
│   ├── ansible.cfg             # Ansible configuration
│   └── site.yml                # Master playbook
│
├── .gitignore                  # Excludes state files, keys, backend config
└── README.md
```

---

## Prerequisites

- AWS account with permissions for EC2, S3, IAM
- AWS CLI configured (`aws configure`)
- Terraform v1.x or later
- Ansible 2.12 or later
- Python 3.x with `boto3` and `botocore`
- `amazon.aws` Ansible collection

**Install Ansible dependencies:**
```bash
ansible-galaxy collection install amazon.aws
pip3 install boto3 botocore --break-system-packages
```

---

## Getting Started

### 1. Bootstrap Remote State Infrastructure

The S3 bucket for Terraform state must exist before the main configuration can run. A dedicated bootstrap configuration handles this — keeping state infrastructure separate from application infrastructure.

```bash
cd terraform/bootstrap
terraform init
terraform apply
```

This creates:
- S3 bucket with versioning enabled
- Server-side AES256 encryption
- Public access fully blocked
- `prevent_destroy` lifecycle rule

### 2. Provision EC2 Infrastructure

Create your `backend.hcl` (not committed to git):
```hcl
bucket       = "cloudarc-terraform-state-YOUR-ACCOUNT-ID"
key          = "ansible-project/terraform.tfstate"
region       = "us-east-1"
encrypt      = true
use_lockfile = true
```

Create your `terraform.tfvars` (not committed to git):
```hcl
aws_region      = "us-east-1"
instance_type   = "t2.micro"
instance_count  = 2
public_key_path = "~/.ssh/id_rsa.pub"
my_ip_cidr      = "YOUR_IP/32"   # curl ifconfig.me
project_name    = "ansible-config-management"
environment     = "dev"
```

Then:
```bash
cd terraform
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
terraform output
```

### 3. Configure Dynamic Inventory

Verify Ansible can discover your EC2 instances automatically via AWS tags:

```bash
cd ansible
ansible-inventory -i inventory.aws_ec2.yml --graph
```

Expected output:
```
@all:
  |--@aws_ec2:
  |  |--52.x.x.x
  |  |--52.x.x.x
  |--@role_webserver:
  |  |--52.x.x.x
  |  |--52.x.x.x
  |--@env_dev:
  |  |--52.x.x.x
  |  |--52.x.x.x
```

No hardcoded IPs. Instances are discovered live from AWS using the `Role=webserver` and `Environment=dev` tags set by Terraform.

### 4. Run Ansible Playbooks

```bash
ansible-playbook site.yml
```

This applies both roles to all servers in `role_webserver`:

- **base role:** Updates apt cache, installs essential packages (curl, vim, UFW, unattended-upgrades), sets timezone to UTC
- **nginx role:** Installs Nginx, deploys server configuration via template, deploys custom web application, ensures service is running and enabled on boot

Verify the web app is live on both servers:
```bash
curl http://<INSTANCE_1_IP>
curl http://<INSTANCE_2_IP>
```

Each server dynamically renders its own IP in the web page — confirming both were configured by the same single playbook.

---

## Terraform Design Decisions

### Remote State with S3 Backend
Local state files break in team environments — concurrent runs corrupt state, and there is no history. S3 remote state with native locking means:
- State is encrypted at rest
- Only one `terraform apply` can run at a time
- Every state change is versioned and recoverable

### Bootstrap Separation
Terraform cannot use a backend that doesn't exist yet. The `bootstrap/` folder solves the chicken-and-egg problem — it provisions the state bucket using local state (acceptable for a single one-time resource), then all subsequent infrastructure uses the remote backend.

### `backend.hcl` Pattern
The backend block does not support variable interpolation. Hardcoding the account ID in `main.tf` would expose it in version control. The `backend.hcl` partial config pattern keeps sensitive values out of git while still being explicit and auditable locally.

### Variable Validation
Validation blocks catch mistakes at `terraform plan` time with clear error messages rather than silently failing at apply time:
```hcl
validation {
  condition     = contains(["t2.micro", "t3.micro", "t3.small"], var.instance_type)
  error_message = "Instance type must be Free Tier eligible."
}
```

---

## Ansible Design Decisions

### Dynamic Inventory over Static `inventory.ini`
EC2 public IPs change every time instances restart. A static inventory breaks as soon as that happens. The `aws_ec2` dynamic inventory plugin queries AWS live on every run — new servers tagged `Role=webserver` are automatically included with no manual updates.

### Role Structure over Flat Playbook
A single flat playbook becomes unmaintainable as configuration grows. Roles enforce separation of concerns:
- The `base` role handles OS-level configuration (packages, timezone, security)
- The `nginx` role handles the application layer (web server, config, app deployment)
- Each role can be tested, reused, and updated independently

### Jinja2 Templates over Static Files
The course deploys the same static HTML file to every server. Using `template` instead of `copy` means each server renders its own configuration dynamically. The web page displays the server's own IP address — proving both servers were configured independently by the same playbook.

### Handlers for Service Restarts
Rather than always restarting Nginx, a handler only triggers a restart when the configuration file actually changes. This is idempotent and safe — no unnecessary service disruptions on re-runs.

---

## Idempotency Demonstration

Running the playbook a second time without any changes produces:

```
PLAY RECAP
52.x.x.x  : ok=8  changed=0  unreachable=0  failed=0
52.x.x.x  : ok=8  changed=0  unreachable=0  failed=0
```

`changed=0` confirms Ansible verified the desired state on both servers and made no unnecessary changes. This is critical in production — safe re-runs mean playbooks can be used for drift detection, not just initial setup.

---

## Security Considerations

- **SSH access** restricted to deployer's IP via `var.my_ip_cidr` — never open to `0.0.0.0/0`
- **HTTP access** open to `0.0.0.0/0` — intentional for a public web server
- **Terraform state** encrypted at rest with AES256, public access fully blocked
- **SSH private key** never committed — referenced by path only
- **`backend.hcl` and `terraform.tfvars`** in `.gitignore` — account ID and IP never in version control
- **`vault.yml`** placeholder in place — ready for Ansible Vault encryption of any secrets
- **UFW** installed on all managed servers via the base role

---

## Cleanup

To avoid ongoing AWS charges, destroy all resources when done:

```bash
# Destroy EC2 infrastructure
cd terraform
terraform destroy

# Optionally destroy the state bucket (removes all history)
cd bootstrap
terraform destroy
```

> **Note:** The S3 bucket has `prevent_destroy = true`. To destroy it, first remove that lifecycle rule from `bootstrap/main.tf`, then run `terraform destroy`.

---

## Key Learnings

**Terraform:**
- Remote state backends cannot use variable interpolation — use `backend.hcl` partial config instead
- Bootstrap separation solves the chicken-and-egg problem of state infrastructure
- Variable validation blocks fail fast at plan time with meaningful error messages
- EC2 tags set by Terraform become the source of truth for Ansible group membership

**Ansible:**
- Dynamic inventory with `aws_ec2` plugin eliminates hardcoded IPs entirely
- Role structure is mandatory for maintainable, reusable configuration
- `template` module with Jinja2 enables per-server dynamic configuration from a single source
- Handlers ensure service restarts only when configuration actually changes
- `changed=0` on a re-run is the proof of idempotency — the most important property for production playbooks

---

*Built as a hands-on DevOps Engineer portfolio project demonstrating production-grade configuration management on AWS.*
