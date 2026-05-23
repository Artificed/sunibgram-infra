resource "aws_db_subnet_group" "this" {
  name       = "${var.project}-${var.env}"
  subnet_ids = var.subnet_ids

  tags = {
    Name = "${var.project}-${var.env}"
  }
}

resource "aws_security_group" "this" {
  name        = "${var.project}-${var.env}-db"
  description = "Postgres ingress from app security group(s) only"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project}-${var.env}-db"
  }
}

resource "aws_vpc_security_group_ingress_rule" "from_app" {
  for_each = toset(var.allowed_security_group_ids)

  security_group_id            = aws_security_group.this.id
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "Postgres from app"
}

resource "random_password" "this" {
  length      = 32
  special     = true
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
  min_special = 1

  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "aws_db_instance" "this" {
  identifier = "${var.project}-${var.env}"

  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage     = var.allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true
  max_allocated_storage = 0

  db_name  = var.db_name
  username = var.username
  password = random_password.this.result

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]
  publicly_accessible    = false
  multi_az               = false

  backup_retention_period = var.backup_retention_days
  backup_window           = "16:00-17:00"
  maintenance_window      = "sun:17:00-sun:18:00"

  auto_minor_version_upgrade = true
  deletion_protection        = var.deletion_protection
  skip_final_snapshot        = !var.deletion_protection
  apply_immediately          = false
}
