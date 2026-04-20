# Infrastructure

Terraform configuration for managing cloud infrastructure on AWS + Cloudflare.

## What gets created

- 2 EC2 instances (`web_server` and `app`)
- Route53 hosted zone for a subdomain
- A records pointing to both instances
- NS delegation records in Cloudflare
- Security groups with locked-down access rules
- SSH key pair

## Architecture

```
Internet
   │
   ├─ :80 / :443 ──► web_server (public IP)
   │                       │
   │                       └─ :8080 ──► app (private IP, VPC only)
   │
   └─ :22 (your IP only) ──► web_server
                         └──► app (via jump host)
```

DNS delegation: NS records in Cloudflare point the subdomain to the Route53 hosted zone.

---

## Prerequisites

- Ubuntu 24.04
- AWS account with an IAM user that has EC2, Route53, S3, and DynamoDB permissions
- Cloudflare account with an existing domain

---

## 1. Install Terraform

```bash
wget -O - https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
sudo tee /etc/apt/sources.list.d/hashicorp.list

sudo apt update && sudo apt install terraform -y

terraform -version
```

---

## 2. Install and configure AWS CLI

```bash
sudo apt install awscli -y
aws configure
```

Enter your AWS credentials when prompted:
```
AWS Access Key ID: <your key>
AWS Secret Access Key: <your secret>
Default region name: us-east-1
Default output format: json
```

---

## 3. Generate an SSH key (if you don't have one)

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519
```

---

## 4. Create the S3 backend and DynamoDB lock table

These are created once manually before Terraform runs.

```bash
# Create S3 bucket (use a unique name — no underscores allowed)
aws s3api create-bucket \
  --bucket your-unique-bucket-name \
  --region us-east-1

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket your-unique-bucket-name \
  --versioning-configuration Status=Enabled

# Create DynamoDB lock table
aws dynamodb create-table \
  --table-name terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region us-east-1
```

Then update `providers.tf` with your bucket name:

```hcl
backend "s3" {
  bucket         = "your-unique-bucket-name"
  key            = "infra/terraform.tfstate"
  region         = "us-east-1"
  encrypt        = true
  dynamodb_table = "terraform-locks"
}
```

---

## 5. Create a Cloudflare API token

1. Go to [dash.cloudflare.com](https://dash.cloudflare.com) → My Profile → API Tokens → Create Token
2. Use the **Edit zone DNS** template
3. Under **Permissions**, add a second row: `Zone | Zone | Read`
4. Under **Zone Resources**, select your specific domain
5. Click Continue to summary → Create Token
6. **Copy the token immediately** — it's only shown once

---

## 6. Fill in your variables

```bash
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars
```

| Variable | Where to find it |
|---|---|
| `cloudflare_api_token` | Token created in step 5 |
| `cloudflare_zone_id` | Cloudflare dashboard → your domain → Overview → right sidebar |
| `cloudflare_account_id` | Cloudflare dashboard → your domain → Overview → right sidebar |
| `domain` | Your root domain, e.g. `example.pp.ua` |
| `subdomain` | Subdomain for Route53, e.g. `aws.example.pp.ua` |
| `my_ip` | Run `curl ifconfig.me` and append `/32`, e.g. `1.2.3.4/32` |
| `aws_region` | `us-east-1` (must match your `aws configure` region) |
| `ami_id` | Find correct AMI for your region (see below) |
| `instance_type` | `t3.micro` |
| `public_key_path` | `~/.ssh/id_ed25519.pub` |

### Find the correct Ubuntu 22.04 AMI for your region

```bash
aws ec2 describe-images \
  --owners 099720109477 \
  --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*" \
            "Name=state,Values=available" \
  --query "sort_by(Images, &CreationDate)[-1].ImageId" \
  --output text \
  --region us-east-1
```

Use the returned AMI ID as your `ami_id` value.

---

## 7. Initialize Terraform

```bash
terraform init
```

---

## 8. Create the Route53 zone first (required workaround)

Due to a Terraform limitation where `count` can't depend on unknown values, the Route53 zone must be created before the full apply:

```bash
terraform apply -target=aws_route53_zone.sub
```

Type `yes` when prompted.

---

## 9. Import your existing Cloudflare zone

```bash
terraform import cloudflare_zone.main <your-cloudflare-zone-id>
```

Your zone ID is the same value as `cloudflare_zone_id` in your `terraform.tfvars`.

---

## 10. Apply the full configuration

```bash
terraform apply
```

Review the plan and type `yes` to confirm. After apply you will see:

```
Outputs:

app_ip               = "172.x.x.x"        # private IP
web_server_ip        = "184.x.x.x"        # public IP
route53_name_servers = [...]
```

---

## 11. Connect via SSH

```bash
# Connect to web_server directly
ssh ubuntu@<web_server_ip>

# Connect to app server through web_server as jump host
ssh -A -J ubuntu@<web_server_ip> ubuntu@<app_ip>
```

> The `-A` flag forwards your SSH agent so the jump host can authenticate to the app server using your local key.

---

## Tear down

```bash
terraform destroy \
  -target=aws_instance.web_server \
  -target=aws_instance.app \
  -target=aws_route53_record.web_server \
  -target=aws_route53_record.app \
  -target=aws_route53_zone.sub \
  -target=aws_security_group.web_server \
  -target=aws_security_group.app \
  -target=aws_key_pair.main \
  -target=cloudflare_record.route53_ns[0] \
  -target=cloudflare_record.route53_ns[1] \
  -target=cloudflare_record.route53_ns[2] \
  -target=cloudflare_record.route53_ns[3]
```

> Note: The Cloudflare zone has `prevent_destroy = true` so it is intentionally excluded — your domain stays intact.

