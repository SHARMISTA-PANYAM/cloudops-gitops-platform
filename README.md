# CloudOps - Automated AWS Infrastructure & Self-Healing GitOps

A hands-on Cloud Engineering portfolio project demonstrating infrastructure as code, Kubernetes container orchestration, automated GitOps delivery, configuration drift correction and operational troubleshooting on AWS.

## Project objectives

- Provision AWS infrastructure using Terraform.
- Run containerized workloads on a lightweight Kubernetes cluster (K3s).
- Deploy applications automatically from GitHub using Argo CD.
- Diagnose and resolve Kubernetes service discovery failures.
- Validate Kubernetes workload recovery and Argo CD configuration self-healing independently.
- Practice resource cleanup and cloud cost management.

## Architecture

<p align="center">
  <img src="./architecture.svg" alt="CloudOps Architecture" width="750"/>
</p>

### Architecture Workflow

- **Terraform:** Provisions AWS infrastructure using Infrastructure as Code.
- **AWS:** Hosts the EC2 instance within a dedicated VPC and public subnet.
- **Kubernetes (K3s):** Orchestrates containerized workloads and maintains application availability at the pod level.
- **GitHub:** Acts as the single source of truth for Kubernetes configurations.
- **Argo CD:** Automates application delivery, synchronization and configuration drift correction.
- **ClusterIP Service:** Provides stable internal networking and service discovery.
- **Nginx:** Runs as two application replicas to demonstrate container orchestration and automatic workload recovery.

The platform demonstrates infrastructure automation, GitOps-based continuous delivery, Kubernetes self-healing and automated configuration drift correction.

The diagram shows logical Service-to-pod connectivity; the demonstration's `kubectl port-forward service/...` selects a backend pod rather than testing Service load balancing.

## Technology stack

| Technology | Responsibility |
|---|---|
| AWS EC2 and VPC | Compute and network infrastructure |
| Terraform | Infrastructure provisioning and teardown |
| Ubuntu 24.04 | Host operating system |
| K3s | Lightweight Kubernetes distribution |
| Argo CD | Automated GitOps synchronization and drift correction |
| GitHub | Version-controlled source of truth |
| Nginx 1.27 Alpine | Sample containerized application |
| SSH / kubectl | Secure access, diagnostics and validation |

## Repository structure


## Repository structure

```text
.
├── terraform/
│   ├── providers.tf
│   ├── variables.tf
│   ├── network.tf
│   ├── security.tf
│   ├── main.tf
│   ├── outputs.tf
│   └── .terraform.lock.hcl
├── kubernetes/
│   ├── deployment.yaml
│   └── service.yaml
├── screenshots/
├── architecture.svg
├── README.md
├── TROUBLESHOOTING.md
└── .gitignore
```

## Infrastructure and security

- Region: `us-east-1`; availability zone used: `us-east-1a`.
- Dedicated VPC (`10.0.0.0/16`) and public subnet (`10.0.1.0/24`), internet gateway and route table.
- One Ubuntu EC2 instance (`m7i-flex.large`, 2 vCPU, 8 GiB RAM).
- Encrypted 20 GiB gp3 root volume, configured for deletion on termination.
- IMDSv2 required; inbound SSH restricted to the operator's public IP.
- Nginx and Argo CD accessed through SSH tunnels and loopback port forwarding, without opening application ports publicly.
- AWS credentials, SSH private keys, local Terraform state and private variable files are excluded from version control and must never be published.

## Implementation and validation

### 1. Infrastructure provisioning

Terraform created the dedicated AWS resources using reusable configuration files.

![Terraform infrastructure](screenshots/01-terraform-infrastructure.png)

### 2. Kubernetes and GitOps deployment

K3s and Argo CD were installed on the provisioned host. The Argo CD application `cloudops-web` tracks the `main` branch and `kubernetes/` directory, deploying into the `default` namespace. Automated sync, prune and self-heal were enabled.

![GitOps deployment](screenshots/02-gitops-deployment.png)

The Nginx Deployment maintained two replicas.

![Deployment verification](screenshots/03-deployment-verification.png)

### 3. Service connectivity incident and recovery

Although the application was Healthy and Synced, its Service initially had no endpoints. The Service selector (`app=cloudops-web`) did not match the pod label (`app=nginx`).

![Missing service endpoints](screenshots/04-service-connectivity-issue.png)

The selector was corrected in Git commit `b7833c8`. Argo CD automatically synchronized the change, restoring two backend endpoints. The Nginx welcome page was then successfully accessed through an SSH tunnel.

![Nginx application](screenshots/05-nginx-application.png)

See [TROUBLESHOOTING.md](TROUBLESHOOTING.md) for incident analysis.

### 4. Kubernetes workload self-healing

**Controlled test:** Delete one Nginx pod while maintaining a desired replica count of two.

```bash
sudo kubectl get pods -l app=nginx -w
# In a separate terminal, substitute a current pod name:
sudo kubectl delete pod <pod-name>
```

**Observed result:** Kubernetes created a replacement pod and restored two ready replicas without changing Git configuration.

![Kubernetes self-healing](screenshots/06-kubernetes-self-healing.png)

### 5. Argo CD configuration self-healing

**Controlled test:** Manually scale the live Deployment to four replicas while Git declares two.

```bash
sudo kubectl get deployment nginx -w
# In a separate terminal:
sudo kubectl scale deployment nginx --replicas=4
```

**Observed result:** Argo CD detected drift and automatically restored the desired replica count to two. The additional replicas did not need to become ready before reconciliation occurred.

![Argo CD self-healing](screenshots/07-argocd-self-healing.png)

The application controller recorded an automated partial sync at the same Git revision, followed by Synced and Healthy status.

![Argo CD recovery events](screenshots/08-argocd-recovery-events.png)

## Reproduction guide

### Prerequisites

An AWS account with appropriate permissions, AWS CLI authentication, Terraform, Git, SSH client and an SSH key pair. Confirm instance eligibility, region/AZ availability and pricing before provisioning.

1. Clone this repository and enter `terraform/`.
2. Review `variables.tf` and create a private `terraform.tfvars` with the required inputs, including your public SSH key and authorized SSH source CIDR. Do not commit it.
3. Run `terraform init`, `terraform validate`, `terraform plan` and `terraform apply` after reviewing the plan.
4. Connect to the resulting EC2 public IP using your SSH private key and the `ubuntu` user.
5. Install K3s and verify the node:

```bash
curl -sfL https://get.k3s.io | sh -s - server --disable=traefik --disable=servicelb
sudo kubectl get nodes
```

6. Install Argo CD and check its workloads:

```bash
sudo kubectl create namespace argocd
sudo kubectl apply --server-side -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
sudo kubectl get pods -n argocd
```

7. Forward the Argo CD service on the host, and open a separate local SSH tunnel:

```bash
# EC2 terminal
sudo kubectl port-forward svc/argocd-server -n argocd 8080:443
# Local terminal (substitute your own key path and host)
ssh -i <private-key-path> -N -L 8080:127.0.0.1:8080 ubuntu@<ec2-public-ip>
```

8. Open `https://localhost:8080`. Obtain the initial administrator password privately using the Argo CD initial admin secret or CLI, and change it. Never publish the password. Create an application with these settings:

| Setting | Value |
|---|---|
| Application | `cloudops-web` |
| Project | `default` |
| Repository | This repository (or your fork) |
| Revision | `main` |
| Path | `kubernetes` |
| Destination server | `https://kubernetes.default.svc` |
| Namespace | `default` |
| Automated sync / prune / self-heal | Enabled |

9. Verify the application and endpoints:

```bash
sudo kubectl get deployments,pods,svc
sudo kubectl get endpointslices -l kubernetes.io/service-name=cloudops-service
```

10. Access Nginx using a second pair of forwarding sessions:

```bash
# EC2 terminal
sudo kubectl port-forward svc/cloudops-service 9090:80
# Local terminal
ssh -i <private-key-path> -N -L 9090:127.0.0.1:9090 ubuntu@<ec2-public-ip>
```

Open `http://localhost:9090` and perform the controlled tests above. Keep forwarding sessions open while accessing the interfaces.

Installation commands use moving K3s/Argo CD release references, as in the original lab; production or strictly reproducible builds should pin tested versions and verify installation sources.

## Cleanup and cost control

This is a temporary lab, not an always-on service. After recording the demonstration, review and destroy only the Terraform-managed project resources using the original local state:

```bash
terraform state list
terraform plan -destroy
terraform destroy
terraform state list
```

Verify the EC2 instance is terminated, its root volume is removed, and the project's network resources are deleted. Do not delete unrelated AWS resources or IAM identities. AWS billing data may update with a delay. Cleanup is a planned final step; completion is not asserted here.

## Scope and limitations

- Single-node cluster: pod recovery is demonstrated, not node-level high availability or disaster recovery.
- Terraform automates AWS provisioning; K3s and Argo CD installation and initial application setup were manual.
- GitOps continuous delivery is demonstrated, not a full CI build/test pipeline.
- Nginx is a sample workload, not a custom business application.
- Browser access validates a forwarded backend, not public ingress or production load balancing.
- No production monitoring, autoscaling, or measured recovery-time SLA is claimed.

## Key outcomes

Successfully provisioned a cloud environment, deployed a containerized application with GitOps, diagnosed a real service discovery configuration issue, and verified two independent reconciliation mechanisms through controlled tests and controller logs.
