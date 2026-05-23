module "vpc" {
  source = "../../modules/vpc"

  project    = var.project
  env        = "prod"
  cidr_block = "10.0.0.0/16"
  azs        = ["ap-southeast-3a", "ap-southeast-3b"]

  public_subnet_cidrs  = ["10.0.0.0/20", "10.0.16.0/20"]
  private_subnet_cidrs = ["10.0.128.0/20", "10.0.144.0/20"]

  enable_nat_gateway = false
}

module "ec2_app" {
  source = "../../modules/ec2-app"

  project       = var.project
  env           = "prod"
  vpc_id        = module.vpc.vpc_id
  subnet_id     = module.vpc.public_subnet_ids[0]
  instance_type = var.app_instance_type
}
