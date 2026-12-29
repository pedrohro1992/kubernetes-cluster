terraform {
  required_version = ">= 1.14.4"
  backend "s3" {
    key          = "networking/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = { Project = "homelab", ManagedBy = "Terraform" }
  }
}

resource "aws_vpc" "lab" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "homelab" }
}

resource "aws_internet_gateway" "public" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "homelab" }
}

resource "aws_subnet" "tier" {
  for_each = {
    public  = "10.0.101.0/24"
    private = "10.0.201.0/24"
  }
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = each.value
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = false
  tags                    = { Name = "homelab-${each.key}" }
}

resource "aws_route_table" "tier" {
  for_each = aws_subnet.tier
  vpc_id   = aws_vpc.lab.id
  tags     = { Name = "homelab-${each.key}" }
}

resource "aws_route_table_association" "tier" {
  for_each       = aws_subnet.tier
  route_table_id = aws_route_table.tier[each.key].id
  subnet_id      = each.value.id
}

resource "aws_route" "internet" {
  route_table_id         = aws_route_table.tier["public"].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.public.id
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id          = aws_vpc.lab.id
  service_name    = "com.amazonaws.us-east-1.s3"
  route_table_ids = [aws_route_table.tier["private"].id]
}
