data "aws_s3_bucket" "alb_logs" {
  bucket = var.bucket_name
}


resource "aws_alb" "Gatus_alb" {
  name               = var.alb
  load_balancer_type = "application"
  security_groups    = [var.sg]
  internal           = false

  subnets = var.public_subnet_cidr

  access_logs {
    bucket  = data.aws_s3_bucket.alb_logs.id
    enabled = true
  }

  tags = {
    Environment = "prod"
  }
}
resource "aws_alb_target_group" "alb_target_group" {
  target_type = "ip"
  port        = 8080
  protocol    = "HTTP"
  vpc_id      = var.vpc_id

  health_check {
    path                = "/health"
    port                = 8080
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    matcher             = "200"
  }
}


resource "aws_lb_listener" "redirect_to_https" {
  load_balancer_arn = aws_alb.Gatus_alb.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}



resource "aws_lb_listener" "forward_to_gatus_taget_group" {
  load_balancer_arn = aws_alb.Gatus_alb.arn
  port              = "443"
  protocol          = "HTTPS"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_alb_target_group.alb_target_group.arn
  }
}