locals {
  account_id = data.aws_caller_identity.current.account_id
}

resource "aws_iam_role" "snapshots" {
  name = "homelab-data-snapshots"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "dlm.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = {
        StringEquals = { "aws:SourceAccount" = local.account_id }
        ArnLike      = { "aws:SourceArn" = "arn:aws:dlm:us-east-1:${local.account_id}:policy/*" }
      }
    }]
  })
}

resource "aws_iam_role_policy" "snapshots" {
  name = "homelab-data-only"
  role = aws_iam_role.snapshots.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ec2:DescribeVolumes", "ec2:DescribeSnapshots", "ec2:DescribeInstances", "ec2:DescribeAvailabilityZones", "ec2:DescribeSnapshotTierStatus"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = "ec2:CreateSnapshot"
        Resource = [aws_ebs_volume.data.arn, "arn:aws:ec2:us-east-1::snapshot/*"]
      },
      {
        Effect   = "Allow"
        Action   = "ec2:CreateTags"
        Resource = "arn:aws:ec2:us-east-1::snapshot/*"
      },
      {
        Effect    = "Allow"
        Action    = "ec2:DeleteSnapshot"
        Resource  = "arn:aws:ec2:us-east-1::snapshot/*"
        Condition = { StringEquals = { "ec2:ResourceTag/BackupSet" = "homelab-data-daily" } }
      }
    ]
  })
}

resource "aws_dlm_lifecycle_policy" "data" {
  description        = "Daily encrypted homelab data snapshots"
  execution_role_arn = aws_iam_role.snapshots.arn
  state              = "ENABLED"
  depends_on         = [aws_iam_role_policy.snapshots]

  policy_details {
    resource_types = ["VOLUME"]
    target_tags    = { Name = aws_ebs_volume.data.tags["Name"] }
    schedule {
      name      = "daily-after-nightly-stop"
      copy_tags = false
      tags_to_add = {
        Project   = "homelab"
        BackupSet = "homelab-data-daily"
      }
      create_rule {
        interval      = 24
        interval_unit = "HOURS"
        times         = ["05:00"]
      }
      retain_rule {
        count = 3
      }
    }
  }
}

output "snapshot_policy_id" {
  value = aws_dlm_lifecycle_policy.data.id
}
