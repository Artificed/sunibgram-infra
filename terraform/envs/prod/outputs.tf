output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "app_instance_id" {
  value = module.ec2_app.instance_id
}

output "app_public_ip" {
  value = module.ec2_app.public_ip
}

output "ecr_repositories" {
  value = { for k, r in module.ecr.repositories : k => r.repository_url }
}
