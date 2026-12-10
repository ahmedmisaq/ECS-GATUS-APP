resource "aws_s3_bucket" "alb_logs" {
  bucket = var.bucket_name

  tags = {
    Name        = "alb-logs"
    Environment = "prod"
  }
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_policy" "allow_access_from_another_account" {
  bucket = aws_s3_bucket.alb_logs.id
  policy = data.aws_iam_policy_document.allow_access_from_another_account.json
}

data "aws_iam_policy_document" "allow_access_from_another_account" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logdelivery.elasticloadbalancing.amazonaws.com"]

    }


    actions = [
      "s3:PutObject"
    ]
    resources = ["${aws_s3_bucket.alb_logs.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"]
  }
}

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket_server_side_encryption_configuration" "s3_encryption" {
  bucket = aws_s3_bucket.alb_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# S3 Bucket to capture terraform state with state-locking
resource "aws_s3_bucket" "tf_remote_state" {
  bucket        = "gatus-remote-state432102"
  force_destroy = false
  lifecycle {
    prevent_destroy = true
  }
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
          "ecr:BatchCheckLayerAvailability",
          "ecr:DescribeImages",
          "ecr:BatchGetImage",
          "ecr:GetAuthorizationToken"

        ]
        Effect   = "Allow"
        Resource = "arn:aws:ecr:eu-north-1:117889972608:repository/gatus-terraform-ecr"
      },
      {
        "Effect" : "Allow",
        "Action" : "ecr:GetAuthorizationToken",
        "Resource" : "*"
      }
    ]
  })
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
      "s3:GetBucketLocation",
      "s3:GetEncryptionConfiguration",
    ]
    resources = [
      aws_s3_bucket.tf_remote_state.arn,
    ]
  }

  statement {
    actions = [
      "s3:GetObject",
      "s3:PutObject",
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
      "ec2:DescribeAddressesAttribute",
      "ec2:DeleteVpc",
      "ec2:CreateSubnet",
      "ec2:CreateInternetGateway",
      "ec2:CreateSecurityGroup",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DeleteRouteTable",
      "ec2:DetachInternetGateway",
      "ec2:DisassociateAddress",
      "ec2:ReleaseAddress",
    ]

    resources = ["*"]
  }


  statement {
    sid    = "EC2WriteAccess"
    effect = "Allow"

    actions = [
      "ec2:CreateVpc",
      "ec2:AllocateAddress",
      "ec2:CreateTags",
      "ec2:ModifyVpcAttribute",
      "ec2:ModifySubnetAttribute",
      "ec2:AttachInternetGateway",
      "ec2:RevokeSecurityGroupEgress",
      "ec2:AuthorizeSecurityGroupIngress",
      "ec2:AuthorizeSecurityGroupEgress",
      "ec2:RevokeSecurityGroupIngress",
      "ec2:CreateRoute",
      "ec2:AssociateRouteTable",
      "ec2:DeleteInternetGateway",
      "ec2:CreateRouteTable",
      "ec2:CreateNatGateway",
      "ec2:DisassociateRouteTable",
      "ec2:DeleteSubnet",
      "ec2:DeleteSecurityGroup",
      "ec2:DeleteRouteTable",
      "ecs:DeregisterTaskDefinition"
    ]

    resources = [
      "arn:aws:ec2:eu-north-1:117889972608:vpc/*",
      "arn:aws:ec2:eu-north-1:117889972608:elastic-ip/*",
      "arn:aws:ec2:eu-north-1:117889972608:subnet/*",
      "arn:aws:ec2:eu-north-1:117889972608:internet-gateway/*",
      "arn:aws:ec2:eu-north-1:117889972608:security-group/*",
      "arn:aws:ec2:eu-north-1:117889972608:security-group/*",
      "arn:aws:ec2:eu-north-1:117889972608:route-table/*",
      "arn:aws:ec2:eu-north-1:117889972608:subnet/*",
      "arn:aws:ec2:eu-north-1:117889972608:natgateway/*"
    ]
  }

  statement {
    sid    = "ECSWriteAccess"
    effect = "Allow"

    actions = [
      "ecs:CreateCluster",
      "ecs:TagResource",
      "ecs:RegisterTaskDefinition",
      "ecs:DeregisterTaskDefinition",
      "ecs:CreateService",
      "ecs:DeleteCluster",
      "ec2:DeleteSecurityGroup",
      "ecs:DeregisterTaskDefinition"
    ]

    resources = [
      "arn:aws:ecs:eu-north-1:117889972608:cluster/gatus-app"
    ]
  }

  statement {
    sid    = "IAMReadAccess"
    effect = "Allow"

    actions = [
      "iam:Generate*",
      "iam:Get*",
      "iam:List*",
      "iam:TagPolicy",
      "iam:TagRole",
      "s3:GetBucketPolicy",
      "ecr:DescribeRepositories",
      "ecr:CreateRepository",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchGetImage",
      "s3:PutEncryptionConfiguration",
      "acm:DescribeCertificate",
      "ecs:DescribeClusters",
      "ecs:TagResource",
      "ecs:RegisterTaskDefinition",
      "s3:GetEncryptionConfiguration",
      "ec2:DescribeVpcAttribute",
      "EC2:DescribeAvailabilityZones",
      "acm:ListTagsForCertificate",
      "ecr:ListTagsForResource",
      "ecs:DescribeTaskDefinition",
      "ecs:CreateService",
      "ecs:DescribeServices",
      "ecs:UpdateService",
      "ecs:DeleteService",
      "acm:DeleteCertificate",
      "iam:DetachRolePolicy",
      "iam:DeletePolicy",
      "ecs:DeregisterTaskDefinition",
      "ec2:DeleteNatGateway"
    ]
    resources = ["*"]
  }
  statement {
    sid    = "IAMWriteAccess"
    effect = "Allow"

    actions = [
      "iam:CreateRole",
      "iam:CreatePolicy",
      "iam:AttachRolePolicy",
      "iam:PassRole",
      "iam:DeleteRole"
    ]
    resources = [
      "arn:aws:iam::117889972608:role/gatus-execution-role",
      "arn:aws:iam::117889972608:policy/gatus-app-ecr"
    ]
  }

  statement {
    sid    = "ACMReadAccess"
    effect = "Allow"

    actions = [
      "acm:ListTagsForCertificate",
      "acm:RequestCertificate",
      "acm:AddTagsToCertificate"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ECRReadAccess"
    effect = "Allow"

    actions = [
      "ecr:ListTagsForResource",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories"
    ]
    resources = ["arn:aws:ecr:eu-north-1:117889972608:repository/*"]
  }


  statement {
    sid    = "S3ReadAccess"
    effect = "Allow"

    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation",
      "s3:GetBucketTagging",
      "s3:GetEncryptionConfiguration"
    ]
    resources = ["arn:aws:s3:::gatus-alb-logs-345678"]
  }


  statement {
    sid    = "ELBReadAccess"
    effect = "Allow"

    actions = [
      "elasticloadbalancing:DescribeLoadBalancers",
      "elasticloadbalancing:DescribeTargetGroups",
      "elasticloadbalancing:CreateTargetGroup",
      "elasticloadbalancing:AddTags",
      "elasticloadbalancing:ModifyTargetGroupAttributes",
      "elasticloadbalancing:DescribeTargetGroupAttributes",
      "elasticloadbalancing:DescribeTags",
      "elasticloadbalancing:CreateLoadBalancer",
      "elasticloadbalancing:ModifyLoadBalancerAttributes",
      "elasticloadbalancing:DescribeLoadBalancerAttributes",
      "elasticloadbalancing:DeleteLoadBalancer",
      "elasticloadbalancing:CreateListener",
      "elasticloadbalancing:DescribeListeners",
      "elasticloadbalancing:DescribeListenerAttributes",
      "elasticloadbalancing:DeleteListener",
      "elasticloadbalancing:DeleteTargetGroup"
    ]

    resources = ["*"]
  }
}


resource "aws_iam_role_policy_attachment" "Route_table_Access_Policy_attachment" {
  role       = aws_iam_role.github_actions_role.name
  policy_arn = aws_iam_policy.github_route_table_policy.arn
}


resource "aws_ecr_repository" "Gatus_ECR" {
  name                 = var.ecr
  image_tag_mutability = "IMMUTABLE_WITH_EXCLUSION"

  image_scanning_configuration {
    scan_on_push = true
  }

  image_tag_mutability_exclusion_filter {
    filter      = "latest"
    filter_type = "WILDCARD"
  }
}