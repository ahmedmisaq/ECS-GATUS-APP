# S3 Bucket to capture terraform state with state-locking
resource "aws_s3_bucket" "tf_remote_state" {
  bucket        = "gatus-remote-state432102"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "tf_remote_state" {
  bucket = aws_s3_bucket.tf_remote_state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "tf_remote_state" {
  bucket = aws_s3_bucket.tf_remote_state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}


resource "aws_s3_bucket_server_side_encryption_configuration" "tf_remote_state" {
  bucket = aws_s3_bucket.tf_remote_state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}


resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.github.certificates[0].sha1_fingerprint]

  tags = {
    Name    = "github-actions-oidc"
    Purpose = "CI/CD pipeline authentication"
  }
}

data "tls_certificate" "github" {
  url = "https://token.actions.githubusercontent.com"
}

resource "aws_iam_role" "github_actions_role" {

  name = "github-actions-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Action = "sts:AssumeRoleWithWebIdentity"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }

          StringLike = {
            "token.actions.githubusercontent.com:sub" = var.allowed_subjects
          }
        }
    }]
  })
}

resource "aws_iam_policy" "github_policy" {
  name        = "Github_ECR_Push"
  path        = "/"
  description = "My test policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "ecr:CompleteLayerUpload",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability"
        ]
        Effect   = "Allow"
        Resource = data.aws_ecr_repository.Gatus_ECR.arn
      },
      {
        "Effect" : "Allow",
        "Action" : "ecr:GetAuthorizationToken",
        "Resource" : "*"
      }
    ]
  })
}

data "aws_ecr_repository" "Gatus_ECR" {
  name = "gatus-terraform-ecr"
}


resource "aws_iam_role_policy_attachment" "github_policy_attachment" {
  role       = aws_iam_role.github_actions_role.name
  policy_arn = aws_iam_policy.github_policy.arn

}

resource "aws_iam_role_policy_attachment" "S3_Access_Policy_attachment" {
  role       = aws_iam_role.github_actions_role.name
  policy_arn = aws_iam_policy.github_s3_policy.arn
}

resource "aws_iam_policy" "github_s3_policy" {
  name        = "S3_Access_Policy"
  path        = "/"
  description = "My S3 policy"
  policy      = data.aws_iam_policy_document.github_actions_s3_access.json
}


data "aws_iam_policy_document" "github_actions_s3_access" {
  statement {

    actions = [
      "s3:ListBucket",
      "s3:GetEncryptionConfiguration",
      "s3:GetBucketLocation",
    ]
    resources = [
      aws_s3_bucket.tf_remote_state.arn,
    ]
  }

  statement {
    actions = [
      "s3:GetObject",
      "s3:PutObject"
    ]

    resources = [
      "${aws_s3_bucket.tf_remote_state.arn}/ECS_GATUS/terraform/terraform.tfstate"
    ]
  }

  statement {

    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "S3:GetBucketEncryption",
      "s3:GetEncryptionConfiguration"
    ]

    resources = [
      "${aws_s3_bucket.tf_remote_state.arn}/ECS_GATUS/terraform/terraform.tfstate.tflock"
    ]
  }
}


# Route table permission


resource "aws_iam_policy" "github_route_table_policy" {
  name        = "Route_table_Access_Policy"
  path        = "/"
  description = "My Route table_Access policy"
  policy      = data.aws_iam_policy_document.github_actions_route_table_access.json
}


data "aws_iam_policy_document" "github_actions_route_table_access" {
  statement {

    actions = [
      "ec2:DescribeRouteTables",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "EC2ReadAccess"
    effect = "Allow"

    actions = [
      "ec2:DescribeRouteTables",
      "ec2:DescribeAddresses",
      "ec2:DescribeVpcs",
      "ec2:DescribeSubnets",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeNatGateways",
      "ec2:DescribeInternetGateways",
      "ec2:DescribeAddressesAttribute"
    ]

    resources = ["*"]
  }

  statement {
    sid    = "IAMReadAccess"
    effect = "Allow"

    actions = [
      "iam:Generate*",
      "iam:Get*",
      "iam:List*",
      "s3:GetBucketPolicy",
      "ecr:DescribeRepositories",
      "acm:DescribeCertificate",
      "ecs:DescribeClusters",
      "s3:GetEncryptionConfiguration",
      "ec2:DescribeVpcAttribute",
      "EC2:DescribeAvailabilityZones",
      "acm:ListTagsForCertificate",
      "ecr:ListTagsForResource"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ACMReadAccess"
    effect = "Allow"

    actions = [
      "acm:ListTagsForCertificate"
    ]
    resources = ["arn:aws:acm:eu-north-1:117889972608:certificate/ca00e948-28a9-4130-ad90-ef5e519c42f5"]
  }

  statement {
    sid    = "ECRReadAccess"
    effect = "Allow"

    actions = [
      "ecr:ListTagsForResource"
    ]
    resources = ["arn:aws:ecr:eu-north-1:117889972608:repository/gatus-terraform-ecr"]
  }


  statement {
    sid    = "S3ReadAccess"
    effect = "Allow"

    actions = [
      "s3:GetEncryptionConfiguration"
    ]
    resources = ["arn:aws:s3:::gatus-alb-logs-345678"]
  }


  statement {
    sid    = "ELBReadAccess"
    effect = "Allow"

    actions = [
      "elasticloadbalancing:DescribeLoadBalancers"
    ]

    resources = ["arn:aws:elasticloadbalancing:eu-north-1:117889972608:loadbalancer/app/gatus-terraform-alb/9b0ec9602a657d3a"]
  }

  statement {
    sid    = "ELLTGReadAccess"
    effect = "Allow"

    actions = [
      "elasticloadbalancing:DescribeTargetGroups"
    ]
    resources = ["arn:aws:elasticloadbalancing:eu-north-1:117889972608:targetgroup/tf-8fddc1f323a050b901b76d7336/f3836fb6a07b1851"]
  }


  statement {
    sid    = "ELBv2LoadbalancerReadAccess"
    effect = "Allow"

    actions = [
      "elasticloadbalancing:DescribeLoadBalancers"
    ]
    resources = ["arn:aws:elasticloadbalancing:eu-north-1:117889972608:loadbalancer/app/gatus-terraform-alb/9b0ec9602a657d3a"]
  }
}


resource "aws_iam_role_policy_attachment" "Route_table_Access_Policy_attachment" {
  role       = aws_iam_role.github_actions_role.name
  policy_arn = aws_iam_policy.github_route_table_policy.arn
}