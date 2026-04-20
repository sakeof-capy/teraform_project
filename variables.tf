variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "eu-central-1"
}

variable "cloudflare_api_token" {
  description = "Cloudflare API token"
  type        = string
  sensitive   = true
}

variable "cloudflare_zone_id" {
  description = "Cloudflare Zone ID for your domain"
  type        = string
}

variable "cloudflare_account_id" {
  description = "Cloudflare Account ID"
  type        = string
}

variable "domain" {
  description = "Your root domain (e.g. example.pp.ua)"
  type        = string
}

variable "subdomain" {
  description = "Subdomain to delegate to Route53 (e.g. aws.example.pp.ua)"
  type        = string
}

variable "my_ip" {
  description = "Your personal IP for SSH access (e.g. 1.2.3.4/32)"
  type        = string
}

variable "ami_id" {
  description = "EC2 AMI ID (Ubuntu 22.04 in your region)"
  type        = string
  default     = "ami-0faab6bdbac9486fb"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.micro"
}

variable "public_key_path" {
  description = "Path to your SSH public key file"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}
