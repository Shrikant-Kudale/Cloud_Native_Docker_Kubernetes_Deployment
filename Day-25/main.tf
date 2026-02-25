module "vpc" {
  source             = "./modules/vpc"
  name               = "${var.cluster_name}-vpc"
  cidr               = var.vpc_cidr
  azs                = var.azs
  cluster_name       = var.cluster_name
  single_nat_gateway = var.environment != "prod"
}

module "eks" {
  source              = "./modules/eks"
  cluster_name        = var.cluster_name
  kubernetes_version  = var.kubernetes_version
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  public_access_cidrs = var.api_public_access_cidrs
  node_groups         = var.node_groups
}
