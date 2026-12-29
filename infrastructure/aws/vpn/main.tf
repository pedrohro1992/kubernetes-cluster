terraform {
  required_version = ">= 1.14.4"
  backend "s3" {
    key          = "vpn/terraform.tfstate"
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

data "aws_subnet" "public" {
  tags = { Name = "homelab-public", Project = "homelab" }
}

data "aws_route_table" "private" {
  vpc_id = data.aws_subnet.public.vpc_id
  tags   = { Name = "homelab-private" }
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/homelab-aws.pub"
}

variable "peer_public_key_path" {
  type    = string
  default = "~/.config/homelab/aws/windows.pub"
}

resource "aws_key_pair" "admin" {
  key_name   = "homelab-admin"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "aws_security_group" "gateway" {
  name   = "homelab-vpn"
  vpc_id = data.aws_subnet.public.vpc_id
  ingress {
    protocol    = "udp"
    from_port   = 51820
    to_port     = 51820
    cidr_blocks = ["0.0.0.0/0"]
  }
  dynamic "ingress" {
    for_each = [80, 443]
    content {
      protocol    = "tcp"
      from_port   = ingress.value
      to_port     = ingress.value
      cidr_blocks = ["10.0.201.10/32"]
    }
  }
  egress {
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_network_interface" "gateway" {
  subnet_id         = data.aws_subnet.public.id
  private_ips       = ["10.0.101.10"]
  source_dest_check = false
  security_groups   = [aws_security_group.gateway.id]
}

resource "aws_eip" "gateway" {
  domain            = "vpc"
  network_interface = aws_network_interface.gateway.id
}

resource "aws_instance" "gateway" {
  lifecycle {
    # The independently managed primary ENI owns this setting.
    ignore_changes = [source_dest_check]
  }
  ami           = "ami-0bc61800db4b2b4d5"
  instance_type = "t3a.micro"
  key_name      = aws_key_pair.admin.key_name
  primary_network_interface {
    network_interface_id = aws_network_interface.gateway.id
  }
  credit_specification {
    cpu_credits = "standard"
  }
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    volume_size = 12
    volume_type = "gp3"
    encrypted   = true
  }
  user_data_replace_on_change = true
  user_data = templatefile("${path.module}/install.sh.tftpl", {
    endpoint = aws_eip.gateway.public_ip
    peer     = trimspace(file(pathexpand(var.peer_public_key_path)))
  })
  tags = { Name = "homelab-pivpn" }
}

resource "aws_route" "gateway" {
  for_each               = toset(["10.215.24.0/24", "0.0.0.0/0"])
  route_table_id         = data.aws_route_table.private.id
  destination_cidr_block = each.value
  network_interface_id   = aws_network_interface.gateway.id
}

output "instance_id" {
  value = aws_instance.gateway.id
}
output "endpoint" {
  value = aws_eip.gateway.public_ip
}
