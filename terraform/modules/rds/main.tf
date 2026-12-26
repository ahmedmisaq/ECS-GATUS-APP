resource "aws_db_instance" "fider_db" {
  identifier                  = "fider"
  allocated_storage           = 20
  storage_type                = "gp3"
  db_name                     = "fider_db"
  engine                      = "postgres"
  engine_version              = "17"
  instance_class              = "db.t3.micro"
  username                    = "fider"
  manage_master_user_password = true
  storage_encrypted           = true
  publicly_accessible         = false
  skip_final_snapshot         = true
  db_subnet_group_name        = aws_db_subnet_group.db_fider_subnet.name
  vpc_security_group_ids      = [aws_security_group.db_fider__sg.id]
  backup_retention_period     = 7
  multi_az                    = false
  auto_minor_version_upgrade  = true
  max_allocated_storage       = 50
  deletion_protection         = false

}

resource "aws_db_subnet_group" "db_fider_subnet" {
  name       = "fider_db_subnet"
  subnet_ids = var.private_subnet_ids
}

resource "aws_security_group" "db_fider__sg" {
  name        = "rds_sg"
  description = "Security group for postgres database"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "allow_ecs" {
  security_group_id            = aws_security_group.db_fider__sg.id
  referenced_security_group_id = var.sg_ecs
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}