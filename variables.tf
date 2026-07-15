variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "vpc_id" {
  description = "Existing VPC ID. A new VPC is not created."
  type        = string
  default     = "vpc-073c0453b2f8bc4db"
}

variable "instance_type" {
  description = "EC2 instance type for both kubeadm nodes."
  type        = string
  default     = "m7i-flex.large"
}

variable "key_name" {
  description = "Existing EC2 key pair name in the selected region."
  type        = string
  default     = "my-key"
}

variable "domain_name" {
  description = "Existing Route53 hosted zone domain name."
  type        = string
  default     = "karimocp.website"
}

variable "subdomain" {
  description = "Subdomain label to create under domain_name."
  type        = string
  default     = "k8s"
}

variable "cluster_name" {
  description = "Name used for AWS resource tags and SSM parameter paths."
  type        = string
  default     = "aws-kubeadm-k8s"
}

variable "admin_cidr" {
  description = "CIDR allowed to SSH to nodes and access the Kubernetes API. Set this explicitly, for example YOUR_PUBLIC_IP/32."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0))
    error_message = "admin_cidr must be a valid CIDR, for example 203.0.113.10/32."
  }
}

variable "letsencrypt_email" {
  description = "Email address registered with Let's Encrypt for cert-manager ACME account."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.letsencrypt_email))
    error_message = "letsencrypt_email must be a valid email address."
  }
}

variable "pod_cidr" {
  description = "Kubernetes pod CIDR used by kubeadm and Calico."
  type        = string
  default     = "192.168.0.0/16"
}

variable "service_cidr" {
  description = "Kubernetes service CIDR used by kubeadm."
  type        = string
  default     = "10.96.0.0/12"
}

variable "ingress_http_node_port" {
  description = "Fixed NodePort for ingress-nginx HTTP traffic."
  type        = number
  default     = 30080
}

variable "ingress_https_node_port" {
  description = "Fixed NodePort for ingress-nginx HTTPS traffic."
  type        = number
  default     = 30443
}

variable "calico_version" {
  description = "Calico release to install. Override if you want a newer tested release."
  type        = string
  default     = "v3.30.2"
}

variable "cert_manager_version" {
  description = "cert-manager release to install. Override if you want a newer tested release."
  type        = string
  default     = "v1.18.2"
}

variable "ingress_nginx_version" {
  description = "ingress-nginx release tag to install. Override if you want a newer tested release."
  type        = string
  default     = "controller-v1.13.0"
}

variable "common_tags" {
  description = "Additional tags applied to AWS resources."
  type        = map(string)
  default     = {}
}
