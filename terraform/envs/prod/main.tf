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
