mock_provider "aws" {
  mock_data "aws_subnet" {
    defaults = {
      id     = "subnet-0123456789abcdef0"
      vpc_id = "vpc-0123456789abcdef0"
    }
  }
  mock_data "aws_servicequotas_service_quota" {
    defaults = { value = 32 }
  }
}

run "insufficient_capacity" {
  command = plan
  override_data {
    target = data.aws_servicequotas_service_quota.spot
    values = { value = 8 }
  }
  expect_failures = [aws_instance.lab]
}

run "private_host" {
  command = plan
  assert {
    condition = (
      !aws_instance.lab.associate_public_ip_address &&
      length(aws_security_group.lab.ingress) == 1 &&
      alltrue([for rule in aws_security_group.lab.ingress :
        rule.protocol == "tcp" && rule.from_port == 22 && rule.to_port == 22 &&
        length(rule.cidr_blocks) == 1 && contains(rule.cidr_blocks, "10.215.24.2/32") &&
        try(length(rule.ipv6_cidr_blocks), 0) == 0 && try(length(rule.security_groups), 0) == 0 &&
        try(length(rule.prefix_list_ids), 0) == 0 && !coalesce(rule.self, false)
      ])
    )
    error_message = "Only the WireGuard administrator may SSH into the private host."
  }
  assert {
    condition = (
      one(one(aws_instance.lab.instance_market_options).spot_options).spot_instance_type == "persistent" &&
      one(one(aws_instance.lab.instance_market_options).spot_options).instance_interruption_behavior == "stop" &&
      aws_ebs_volume.data.encrypted && one(aws_instance.lab.root_block_device).encrypted
    )
    error_message = "Shutdown must preserve encrypted disks."
  }
}
