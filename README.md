# AWS EKS Platform with Terraform & Helm

This repo sets up an Amazon EKS platform using Terraform for the infrastructure and Helm for application delivery. I built this as a step up from a traditional EC2 three-tier setup, keeping worker nodes and Multi-AZ RDS in private subnets, using IRSA instead of broad node IAM roles, and keeping the whole thing reproducible and cheap enough to spin up, test, and tear down cleanly.

![Architecture Diagram](./Architecture_Diagram.jpeg)

## What's Inside

```text
.
├── Architecture_Diagram.jpeg
├── backend-setup/          # One-time bootstrap for the S3 state bucket (local state)
│   └── main.tf
├── backend.tf              # Remote S3 backend (native locking) + AWS & Helm providers
├── main.tf                 # Wires together VPC, EKS, IRSA, RDS, and cluster add-ons
├── variables.tf            # Environment, CIDR, DB, and API access inputs
├── outputs.tf              # Cluster endpoint, RDS endpoint, Secrets Manager & IRSA ARNs
├── modules/
│   ├── vpc/                # Multi-AZ VPC, isolated DB route table, EKS subnet tags
│   ├── eks/                # EKS 1.37 control plane, AL2023 private node groups, OIDC
│   ├── identity/           # Least-privilege IRSA role for the AWS Load Balancer Controller
│   ├── database/           # Multi-AZ PostgreSQL 18.7, Secrets Manager, SG locked to EKS nodes
│   └── addons/             # Helm releases for AWS LB Controller and Metrics Server
└── helm/
    └── my-app/             # Decoupled app chart (unprivileged NGINX, ALB Ingress, HPA, PDB)
```

### Why `backend-setup/` Is Separate

Terraform can't store its remote state inside an S3 bucket that doesn't exist yet. `backend-setup/` solves that chicken-and-egg problem: it runs once with local state to create a versioned, encrypted, private S3 bucket. After that, the main platform in the root directory points to that bucket for remote state and locking. Keeping it separate also means running `terraform destroy` on the EKS platform won't wipe out your state bucket.

---

## Stack & Versions

* **Terraform:** `>= 1.11.0` (AWS provider `~> 6.0`, Helm provider `~> 3.3`)
* **Networking:** `terraform-aws-modules/vpc/aws` `~> 6.0`
* **Compute:** Amazon EKS `1.37` (`terraform-aws-modules/eks/aws` `~> 21.0`), `t3.medium` AL2023 nodes
* **Identity:** `terraform-aws-modules/iam/aws` `~> 6.0` (IRSA)
* **Database:** Multi-AZ RDS PostgreSQL `18.7` (`terraform-aws-modules/rds/aws` `~> 7.0`, `db.t4g.micro`)
* **Add-ons:** AWS Load Balancer Controller `3.7.1`, Metrics Server `3.14.0`, VPC CNI, CoreDNS, kube-proxy
* **App Chart:** `nginxinc/nginx-unprivileged:1.27-alpine` on port `8080`

---

## Moving From EC2 Three-Tier to EKS

Compared to my earlier EC2-based three-tier setup, moving to EKS changes a few practical things:

| Area | EC2 Three-Tier | This EKS Platform |
| :--- | :--- | :--- |
| **Deployments** | EC2 user-data / AMI baking | Container images packaged in a reusable Helm chart |
| **Scaling** | ASG launches new VMs (takes minutes) | HPA scales pods in seconds based on CPU metrics |
| **IAM** | Instance profile shared by everything on the VM | IRSA binds an IAM role to one specific Kubernetes ServiceAccount |
| **Routing** | Static ALB target groups pointing at EC2 instances | Kubernetes Ingress dynamically creates the ALB and routes straight to pod IPs (`target-type: ip`) |
| **Separation** | App and infra scripts often live together | Terraform owns the platform (`modules/`); Helm owns the app (`helm/my-app/`) |

---

## Key Decisions & Trade-Offs

* **Native S3 state locking instead of DynamoDB:** Terraform 1.11+ supports `use_lockfile = true` natively on S3, so there's no need to maintain a DynamoDB lock table anymore. The only catch is you need Terraform `1.11.0` or newer locally.
* **Single NAT Gateway:** I set `single_nat_gateway = true` to avoid paying for two NAT Gateways while testing (~$32–$36/mo saved). For a real production cluster where cross-AZ egress resilience matters, switch `one_nat_gateway_per_az = true`.
* **Truly isolated DB subnets:** By default, the AWS VPC module routes database subnets through the private NAT Gateway. I turned on `create_database_subnet_route_table = true` (with no NAT route) so RDS has zero outbound internet path and only accepts port `5432` from the EKS worker node security group.
* **Non-root containers on port `8080`:** Stock NGINX runs as root on port 80. Switching to `nginxinc/nginx-unprivileged` with `runAsNonRoot: true`, `readOnlyRootFilesystem: true`, and `emptyDir` mounts for `/tmp` and `/var/cache/nginx` hardens the pod. Bonus: port `8080` sits inside EKS's default `1025–65535` cross-node security group rule, so cross-node pod traffic works without extra SG rules.
* **Multi-AZ pod placement & PDB:** Added `topologySpreadConstraints` across `topology.kubernetes.io/zone` and a `PodDisruptionBudget` (`minAvailable: 1`) so replicas actually split across both AZs instead of piling onto one node.
* **HTTP-only Ingress (port 80):** Left TLS off since this demo doesn't attach a custom Route 53 domain or ACM certificate. Adding HTTPS in production is just an ACM ARN + `ssl-redirect` annotation in `values.yaml`.
* **IRSA scope:** Right now IRSA is wired up for the AWS Load Balancer Controller. App-level IRSA (letting a backend app read `db_master_user_secret_arn` from Secrets Manager) is the next logical step once a real database-backed app replaces NGINX.
* **RDS defaults:** Switched to Graviton (`db.t4g.micro`) over `t3.micro` for lower cost, enabled `storage_encrypted = true`, and let AWS Secrets Manager handle the master password. `deletion_protection` and `skip_final_snapshot` are parameterized—set to `false`/`true` by default so `terraform destroy` works cleanly without manual console steps.
* **Consistent tagging:** Shared tags live in `provider "aws" { default_tags }` instead of being copy-pasted across modules, and the same tags are passed to the ALB Controller via `defaultTags` so dynamically created ALBs and target groups inherit them too.

---

## Prerequisites

* AWS CLI v2 configured (`aws sts get-caller-identity`)
* Terraform `>= 1.11.0`
* `kubectl` and `helm` v3

---

## How to Deploy

### 1. Create the Remote State Bucket
Update the bucket name in `backend-setup/main.tf` and `backend.tf` so it's globally unique, then run:

```bash
cd backend-setup
terraform init
terraform apply
```

### 2. Provision the EKS Platform (~20–25 min)
Back at the repo root, optionally lock the public EKS API endpoint down to your own IP using a gitignored `terraform.tfvars` file:

```bash
cd ..
MY_IP=$(curl -s [https://checkip.amazonaws.com](https://checkip.amazonaws.com))
echo "eks_public_access_cidrs = [\"${MY_IP}/32\"]" > terraform.tfvars
```

Then deploy the stack:

```bash
terraform init
terraform validate
terraform apply
```

### 3. Connect `kubectl` and Deploy the App
```bash
aws eks update-kubeconfig --region us-east-1 --name eks-prod-cluster
kubectl get nodes -o wide
kubectl get deployment -n kube-system aws-load-balancer-controller metrics-server

helm lint ./helm/my-app
helm upgrade --install my-app ./helm/my-app --namespace default
kubectl get ingress my-app -w
```

Wait 2–3 minutes for the ALB hostname to show up under `ADDRESS`.

---

## Verification

**1. Check public ALB traffic:**
```bash
ALB_DNS=$(kubectl get ingress my-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl -i "http://${ALB_DNS}"
```

**2. Check private RDS connectivity (and confirm public access is blocked):**
```bash
RDS_ENDPOINT=$(terraform output -raw db_instance_endpoint | cut -d: -f1)

# From inside EKS -> should return "accepting connections"
kubectl run rds-test --image=postgres:18-alpine --restart=Never --rm -it -- \
  pg_isready -h "$RDS_ENDPOINT" -p 5432 -U dbadmin

# From your local machine -> should time out
nc -zv -w 5 "$RDS_ENDPOINT" 5432
```

**3. Trigger an HPA scale-up:**
```bash
# Terminal 1: watch replicas scale from 2 up to 6
kubectl get hpa my-app --watch

# Terminal 2: generate load against the internal Service
kubectl run load-generator --image=busybox:1.36 --restart=Never --rm -it -- /bin/sh -c \
  'for i in 1 2 3 4; do (while true; do wget -q -O- [http://my-app.default.svc.cluster.local](http://my-app.default.svc.cluster.local) > /dev/null; done) & done; wait'
```

### Verification Outputs

<details>
<summary>1. EKS Nodes, Core Add-ons & Multi-AZ Pod Spread</summary>

```text
$ kubectl get nodes -o wide
NAME                          STATUS   ROLES    AGE   VERSION               INTERNAL-IP   EXTERNAL-IP   OS-IMAGE                       KERNEL-VERSION                            CONTAINER-RUNTIME
ip-10-0-10-93.ec2.internal    Ready    <none>   68m   v1.37.3-eks-8ea3626   10.0.10.93    <none>        Amazon Linux 2023.12.20261204  6.18.65-130.183.amzn2023.x86_64 (amd64)   containerd://2.3.7+unknown
ip-10-0-11-203.ec2.internal   Ready    <none>   68m   v1.37.3-eks-8ea3626   10.0.11.203   <none>        Amazon Linux 2023.12.20261204  6.18.65-130.183.amzn2023.x86_64 (amd64)   containerd://2.3.7+unknown

$ kubectl get deployment -n kube-system aws-load-balancer-controller metrics-server
NAME                           READY   UP-TO-DATE   AVAILABLE   AGE
aws-load-balancer-controller   2/2     2            2           67m
metrics-server                 1/1     1            1           67m

$ helm lint ./helm/my-app
==> Linting ./helm/my-app
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed

$ helm upgrade --install my-app ./helm/my-app --namespace default
Release "my-app" has been upgraded. Happy Helming!
NAME: my-app
NAMESPACE: default
STATUS: deployed
REVISION: 3

$ kubectl get pods -o wide
NAME                      READY   STATUS    RESTARTS   AGE   IP            NODE                          NOMINATED NODE   READINESS GATES
my-app-84db58877c-c98nf   1/1     Running   0          35s   10.0.10.245   ip-10-0-10-93.ec2.internal    <none>           <none>
my-app-84db58877c-w27qx   1/1     Running   0          43s   10.0.11.87    ip-10-0-11-203.ec2.internal   <none>           <none>

$ kubectl get pdb my-app
NAME     MIN AVAILABLE   MAX UNAVAILABLE   ALLOWED DISRUPTIONS   AGE
my-app   1               N/A               1                     10m
```

</details>

<details>
<summary>2. Public ALB Ingress & HTTP Routing</summary>

```text
$ kubectl get ingress my-app
NAME     CLASS   HOSTS   ADDRESS                                              PORTS   AGE
my-app   alb     *       k8s-default-myapp-<id>.us-east-1.elb.amazonaws.com   80      11m

$ curl -I "http://${ALB_DNS}"
HTTP/1.1 200 OK
Date: Thu, 10 Dec 2026 17:49:55 GMT
Content-Type: text/html
Content-Length: 615
Connection: keep-alive
Server: nginx/1.27.5
Last-Modified: Wed, 16 Apr 2025 12:55:34 GMT
ETag: "67ffa8c6-267"
Accept-Ranges: bytes
```

</details>

<details>
<summary>3. Private Multi-AZ RDS Connectivity & Public Isolation</summary>

```text
# Inside EKS -> succeeds over private VPC network (port 5432)
$ kubectl run rds-test --image=postgres:18-alpine --restart=Never --rm -it -- \
  pg_isready -h "$RDS_ENDPOINT" -p 5432 -U dbadmin
eks-prod-postgres.<id>.us-east-1.rds.amazonaws.com:5432 - accepting connections
pod "rds-test" deleted from default namespace

# From local machine -> blocked/timed out (confirming private isolation)
$ nc -zv -w 5 "$RDS_ENDPOINT" 5432
nc: connectx to eks-prod-postgres.<id>.us-east-1.rds.amazonaws.com port 5432 (tcp) failed: Operation timed out
```

</details>

<details>
<summary>4. HPA Autoscaling Under Load</summary>

```text
# Replicas scaled up from 2 -> 3 under synthetic load against my-app Service
$ kubectl get hpa my-app --watch
NAME     REFERENCE           TARGETS        MINPODS   MAXPODS   REPLICAS   AGE
my-app   Deployment/my-app   cpu: 41%/50%   2         6         3          23m
my-app   Deployment/my-app   cpu: 40%/50%   2         6         3          23m
my-app   Deployment/my-app   cpu: 41%/50%   2         6         3          24m

$ kubectl get pods
NAME                      READY   STATUS    RESTARTS   AGE
load-generator            1/1     Running   0          4m32s
my-app-84db58877c-7rwmq   1/1     Running   0          3m45s
my-app-84db58877c-c98nf   1/1     Running   0          14m
my-app-84db58877c-w27qx   1/1     Running   0          14m
```

</details>


---

## Clean Teardown

Order matters here. Because the AWS Load Balancer Controller creates the ALB outside of Terraform state, always uninstall the Helm release first—otherwise Terraform deletes the controller before the ALB is removed, leaving orphaned ENIs that block VPC deletion.

```bash
# 1. Remove the app and any leftover test pods
kubectl delete pod load-generator rds-test --ignore-not-found
helm uninstall my-app --namespace default

# 2. Wait ~2 minutes and confirm no EKS ALB is left behind
aws elbv2 describe-load-balancers --region us-east-1 \
  --query 'LoadBalancers[].{Name:LoadBalancerName,State:State.Code}' --output table

# 3. Destroy the platform (~15-20 min)
terraform destroy

# 4. (Optional) Remove the state bucket if you're completely done
cd backend-setup && terraform destroy
```

---

## Possible Next Steps

* GitOps with ArgoCD instead of manual `helm upgrade`
* HTTPS with ACM + Route 53 + ExternalDNS
* External Secrets Operator + app-level IRSA to inject RDS credentials into pods
* Prometheus/Grafana and Fluent Bit for metrics and log aggregation