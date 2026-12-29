terraform {
  required_version = ">= 1.14.4"
  backend "s3" {
    key          = "compute/terraform.tfstate"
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

data "aws_subnet" "private" {
  tags = { Name = "homelab-private", Project = "homelab" }
}

data "aws_servicequotas_service_quota" "spot" {
  service_code = "ec2"
  quota_code   = "L-34B43A08"
}

resource "aws_security_group" "lab" {
  name   = "homelab-private"
  vpc_id = data.aws_subnet.private.vpc_id
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.215.24.2/32"]
  }
  dynamic "egress" {
    for_each = [80, 443]
    content {
      from_port   = egress.value
      to_port     = egress.value
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }
}

resource "aws_instance" "lab" {
  ami                         = "ami-0bc61800db4b2b4d5"
  instance_type               = "m7a.4xlarge"
  subnet_id                   = data.aws_subnet.private.id
  private_ip                  = "10.0.201.10"
  associate_public_ip_address = false
  vpc_security_group_ids      = [aws_security_group.lab.id]
  key_name                    = "homelab-admin"
  user_data                   = file("${path.module}/shutdown.sh")
  user_data_replace_on_change = true
  instance_market_options {
    market_type = "spot"
    spot_options {
      spot_instance_type             = "persistent"
      instance_interruption_behavior = "stop"
    }
  }
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
  }
  lifecycle {
    precondition {
      condition     = data.aws_servicequotas_service_quota.spot.value >= 16
      error_message = "The lab requires at least 16 Standard Spot vCPUs."
    }
  }
  tags = { Name = "homelab-compute" }
}

resource "aws_ebs_volume" "data" {
  availability_zone = aws_instance.lab.availability_zone
  type              = "gp3"
  size              = 150
  encrypted         = true
  tags              = { Name = "homelab-data" }
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_volume_attachment" "data" {
  instance_id = aws_instance.lab.id
  volume_id   = aws_ebs_volume.data.id
  device_name = "/dev/sdf"
}

output "instance_id" {
  value = aws_instance.lab.id
}
output "data_volume" {
  value = aws_ebs_volume.data.id
}
