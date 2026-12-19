data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_region" "current" {}

# Lets the web servers read the database password from Secrets Manager.
# The password is never written into the code or the launch template.
resource "aws_iam_role" "app" {
  name = "${var.project_name}-app-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "read_db_secret" {
  name = "${var.project_name}-read-db-secret"
  role = aws_iam_role.app.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = var.db_secret_arn
    }]
  })
}

resource "aws_iam_instance_profile" "app" {
  name = "${var.project_name}-app-profile"
  role = aws_iam_role.app.name
}

resource "aws_launch_template" "app" {
  name_prefix            = "${var.project_name}-app-"
  image_id               = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  vpc_security_group_ids = [var.app_sg_id]

  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }

  user_data = base64encode(<<-EOF
    #!/bin/bash
    dnf install -y nginx mariadb105 jq
    echo "Hello from $(hostname) - checking database..." > /usr/share/nginx/html/index.html
    systemctl enable --now nginx

    # Read the DB login from Secrets Manager (retry while the IAM role becomes active)
    for i in 1 2 3 4 5 6 7 8; do
      SECRET=$(aws secretsmanager get-secret-value --secret-id ${var.db_secret_arn} --region ${data.aws_region.current.name} --query SecretString --output text 2>/dev/null)
      [ -n "$SECRET" ] && break
      sleep 15
    done
    DB_USER=$(echo "$SECRET" | jq -r .username)
    DB_PASS=$(echo "$SECRET" | jq -r .password)

    # Prove the web server can reach the database
    if MYSQL_PWD="$DB_PASS" mysql -h ${var.db_host} -u "$DB_USER" -D ${var.db_name} -e "SELECT 1" > /dev/null 2>&1; then
      STATUS="CONNECTED"
    else
      STATUS="NOT CONNECTED"
    fi
    echo "Hello from $(hostname) - database: $STATUS" > /usr/share/nginx/html/index.html
  EOF
  )
}

resource "aws_autoscaling_group" "app" {
  name                      = "${var.project_name}-asg"
  min_size                  = 2
  desired_capacity          = 2
  max_size                  = 4
  vpc_zone_identifier       = var.private_subnet_ids
  target_group_arns         = [var.target_group_arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  # Replace the running servers automatically when the launch template changes
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-app"
    propagate_at_launch = true
  }
}
