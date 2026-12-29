# Independent backstop if the guest cannot run its two-hour shutdown timer.
data "aws_caller_identity" "current" {}

resource "aws_scheduler_schedule_group" "lab" {
  name = "homelab-compute"
}

resource "aws_iam_role" "stop" {
  name = "homelab-scheduled-stop"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "scheduler.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = {
        StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id }
        ArnEquals    = { "aws:SourceArn" = aws_scheduler_schedule_group.lab.arn }
      }
    }]
  })
}

resource "aws_iam_role_policy" "stop" {
  name = "stop-private-lab"
  role = aws_iam_role.stop.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "ec2:StopInstances"
      Resource = aws_instance.lab.arn
    }]
  })
}

resource "aws_scheduler_schedule" "stop" {
  name                         = "homelab-nightly-stop"
  group_name                   = aws_scheduler_schedule_group.lab.name
  schedule_expression          = "cron(0 1 * * ? *)"
  schedule_expression_timezone = "America/Sao_Paulo"
  depends_on                   = [aws_iam_role_policy.stop]
  flexible_time_window {
    mode = "OFF"
  }
  target {
    arn      = "arn:aws:scheduler:::aws-sdk:ec2:stopInstances"
    role_arn = aws_iam_role.stop.arn
    input    = jsonencode({ InstanceIds = [aws_instance.lab.id] })
    retry_policy {
      maximum_event_age_in_seconds = 300
      maximum_retry_attempts       = 2
    }
  }
}
