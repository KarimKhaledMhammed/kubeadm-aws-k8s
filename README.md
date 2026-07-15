# Terraform kubeadm Kubernetes on AWS with Route53 + TLS

This project provisions a **2-node kubeadm Kubernetes cluster** on AWS in `us-east-1` using an existing VPC and Route53 hosted zone:

- 1 Amazon Linux 2023 control-plane node
- 1 Amazon Linux 2023 worker node
- containerd runtime
- kubeadm/kubelet/kubectl from the latest stable Kubernetes RPM repo resolved at bootstrap time
- Calico CNI
- Terraform-managed internet-facing AWS Network Load Balancer
- ingress-nginx on fixed NodePorts with NLB TCP passthrough
- cert-manager with Let's Encrypt DNS-01 using Route53
- Route53 alias record for `k8s.karimocp.website`

## Important design choices

### Existing VPC and public subnet discovery

Terraform uses the existing VPC ID from `var.vpc_id` and discovers public subnets dynamically with the EC2 subnet filter `map-public-ip-on-launch = true`. No subnet IDs are hardcoded.

### NLB model

A plain kubeadm cluster does **not** include the AWS cloud-controller-manager, so a Kubernetes `Service` of type `LoadBalancer` would not reliably create an AWS NLB by itself. To keep the cluster simple and avoid adding CCM-specific cloud provider wiring, Terraform creates the NLB explicitly and targets both EC2 instances on fixed ingress-nginx NodePorts:

- HTTP: NLB `:80` -> node `:30080`
- HTTPS: NLB `:443` -> node `:30443`

TLS is terminated by ingress-nginx in-cluster. The NLB is TCP passthrough only.

### kubeadm join command handling

The control-plane user-data script runs `kubeadm init`, generates a short-lived join command with `kubeadm token create --ttl 2h --print-join-command`, and stores it in SSM Parameter Store as a `SecureString` at:

```text
/kubeadm-clusters/aws-kubeadm-k8s/join-command
```

The worker user-data script polls this parameter with decryption and runs the retrieved `kubeadm join` command. The node IAM role is scoped to that parameter path and includes KMS access for SecureString encryption/decryption.

### Route53 DNS-01 for Let's Encrypt

cert-manager uses Route53 DNS-01 challenges and the EC2 instance profile's ambient AWS credentials. The node IAM role includes the Route53 permissions needed to create and clean up `_acme-challenge` TXT records in the looked-up `karimocp.website` hosted zone.

## Files

- `versions.tf` - Terraform and provider version constraints
- `providers.tf` - AWS provider configuration
- `variables.tf` - reusable variables and required inputs
- `data.tf` - existing VPC, AL2023 AMI, public subnets, and Route53 zone lookup
- `iam.tf` - EC2 instance profile, SSM, KMS, SSM Session Manager, and Route53 DNS-01 permissions
- `security_groups.tf` - exact kubeadm/Calico/ingress security group rules
- `ec2.tf` - control-plane and worker instances with user-data
- `nlb.tf` - explicit NLB, TCP listeners, target groups, and instance attachments
- `route53.tf` - Route53 alias record for the NLB
- `outputs.tf` - public IPs, NLB DNS name, HTTPS URL, join parameter location
- `scripts/control_plane.sh.tftpl` - control-plane bootstrap
- `scripts/worker.sh.tftpl` - worker bootstrap
- `k8s/calico-custom-resources.yaml.tftpl` - Calico operator custom resources
- `k8s/clusterissuer.yaml.tftpl` - cert-manager Let's Encrypt Route53 DNS-01 ClusterIssuer
- `k8s/sample-app.yaml.tftpl` - sample nginx Deployment, Service, and Ingress

## Required inputs

Two values are intentionally required because they were not specified and should not be guessed:

- `admin_cidr` - narrow CIDR allowed to SSH and access Kubernetes API, usually your public IP as `/32`
- `letsencrypt_email` - email for Let's Encrypt ACME registration

Create `terraform.tfvars`:

```hcl
admin_cidr       = "203.0.113.10/32"
letsencrypt_email = "you@example.com"
```

You can copy from `terraform.tfvars.example`.

## Deploy

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

The Terraform state backend is local by default; no remote backend is configured.

Bootstrap is handled entirely by EC2 user-data. Terraform may finish before Kubernetes add-ons and certificate issuance complete. Check progress on the instances:

```bash
ssh -i /path/to/my-key.pem ec2-user@$(terraform output -raw control_plane_public_ip)
sudo tail -f /var/log/kubeadm-control-plane-bootstrap.log
```

Worker log:

```bash
ssh -i /path/to/my-key.pem ec2-user@$(terraform output -raw worker_public_ip)
sudo tail -f /var/log/kubeadm-worker-bootstrap.log
```

## Verify Kubernetes

SSH to the control-plane node:

```bash
kubectl get nodes -o wide
kubectl get pods -A
kubectl get ingress
kubectl get certificate,challenge,order
```

Expected high-level result:

- both nodes become `Ready`
- Calico pods are running
- ingress-nginx controller is running
- cert-manager pods are running
- certificate for `k8s.karimocp.website` becomes `Ready=True`

## Verify DNS and HTTPS

After Route53 propagation and Let's Encrypt issuance:

```bash
dig +short k8s.karimocp.website
curl -Iv https://k8s.karimocp.website
curl https://k8s.karimocp.website
```

The sample endpoint should return the default nginx page over HTTPS.

## Security group ports

The node security group allows:

| Purpose | Protocol | Port(s) | Source |
|---|---:|---:|---|
| SSH | TCP | 22 | `admin_cidr` |
| Kubernetes API admin access | TCP | 6443 | `admin_cidr` |
| Kubernetes API node access | TCP | 6443 | node SG |
| Kubelet API | TCP | 10250 | node SG |
| etcd | TCP | 2379-2380 | node SG |
| Calico BGP | TCP | 179 | node SG |
| Calico VXLAN | UDP | 4789 | node SG |
| Calico Typha, if enabled | TCP | 5473 | node SG |
| Calico IP-in-IP | IP protocol 4 | n/a | node SG |
| ingress-nginx HTTP NodePort | TCP | 30080 | internet |
| ingress-nginx HTTPS NodePort | TCP | 30443 | internet |
| Egress | all | all | internet |

NLB TCP instance targets preserve the client source IP, so the fixed NodePorts are open from the internet. They are fixed to `30080` and `30443` instead of opening the full NodePort range.

## Cost implications

Approximate ongoing costs in `us-east-1`:

- **EC2**: 2 × `m7i-flex.large` on-demand. Current public pricing references show about **$0.0958/hour each** in `us-east-1`, so the two nodes are about **$0.1916/hour** or **~$140/month** at 730 hours before taxes/credits.
- **EBS**: 2 × 40 GiB `gp3` root volumes = 80 GiB total. At typical `gp3` pricing around **$0.08/GB-month** in `us-east-1`, this is about **~$6.40/month** for storage, with no extra provisioned IOPS/throughput configured.
- **NLB**: public pricing is about **$0.0225/hour** or **~$16.43/month** for the always-on load balancer, plus Network Load Balancer Capacity Units, commonly listed around **$0.006/NLCU-hour**, and data processing. This is a meaningful always-on cost even with low traffic.
- **Data transfer**: standard AWS internet data transfer out and possible cross-AZ data processing/transfer depending on client traffic and target placement.
- **Route53**: hosted zone already exists; this adds normal DNS query charges. Alias records to AWS load balancers do not incur Route53 query charges in the same way as standard records, but hosted zone/query pricing still applies per AWS pricing rules.
- **SSM Parameter Store**: one standard parameter should be free under normal limits. If you change it to an advanced parameter, charges can apply.

Very rough always-on baseline before traffic, taxes, and Route53 query volume: **~$163/month** (`~$140 EC2 + ~$6.40 EBS + ~$16.43 NLB`).

To stop recurring compute/NLB/EBS costs, run:

```bash
terraform destroy
```

## Notes and caveats

- This is intentionally not HA: one control-plane and one worker only.
- The kubeadm join token is short-lived (`2h`) and stored as an SSM `SecureString`.
- Kubernetes package versions are resolved dynamically at bootstrap from `https://dl.k8s.io/release/stable.txt` and the matching `pkgs.k8s.io` RPM repo.
- Add-on versions are configurable in `variables.tf` with tested defaults:
  - Calico `v3.30.2`
  - cert-manager `v1.18.2`
  - ingress-nginx `controller-v1.13.0`
- cert-manager's Route53 DNS-01 solver relies on pod access to EC2 instance metadata for ambient credentials. This is simple for kubeadm on EC2, but less isolated than IRSA-style pod identity. For stricter production isolation, add a dedicated credential mechanism for cert-manager.
