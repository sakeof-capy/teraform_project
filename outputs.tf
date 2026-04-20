output "web_server_ip" {
  description = "Public IP of web_server"
  value       = aws_instance.web_server.public_ip
}

output "app_ip" {
  description = "Private IP of app server (reachable from web_server within VPC)"
  value       = aws_instance.app.private_ip
}

output "route53_name_servers" {
  description = "NS records delegated to Route53 — these are set in Cloudflare automatically"
  value       = aws_route53_zone.sub.name_servers
}
