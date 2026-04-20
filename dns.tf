# Import existing Cloudflare zone (don't recreate)
# Run: terraform import cloudflare_zone.main <zone_id>
resource "cloudflare_zone" "main" {
  account_id = var.cloudflare_account_id
  zone       = var.domain
  plan       = "free"
  lifecycle {
    prevent_destroy = true
  }
}

# Route53 Hosted Zone for subdomain
resource "aws_route53_zone" "sub" {
  name = var.subdomain
}

# A record for web_server (public — accessible from the internet)
resource "aws_route53_record" "web_server" {
  zone_id = aws_route53_zone.sub.zone_id
  name    = "web.${var.subdomain}"
  type    = "A"
  ttl     = 300
  records = [aws_instance.web_server.public_ip]
}

# A record for app server (private IP — only reachable within VPC from web_server)
resource "aws_route53_record" "app" {
  zone_id = aws_route53_zone.sub.zone_id
  name    = "app.${var.subdomain}"
  type    = "A"
  ttl     = 300
  records = [aws_instance.app.private_ip]
}

# NS records in Cloudflare delegating the subdomain to Route53
resource "cloudflare_record" "route53_ns" {
  count   = length(aws_route53_zone.sub.name_servers)
  zone_id = var.cloudflare_zone_id
  name    = var.subdomain
  type    = "NS"
  content = aws_route53_zone.sub.name_servers[count.index]
  ttl     = 86400
}
