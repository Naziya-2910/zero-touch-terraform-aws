# Zero-Touch Terraform on AWS

A modular, three-tier AWS setup built entirely with Terraform. No AWS resources are created by hand in the console.

## Architecture

```mermaid
flowchart TD
    U[Visitor] -->|HTTP 80| ALB[Application Load Balancer<br/>public subnets]
    ALB --> ASG[Auto Scaling Group<br/>nginx web servers, private subnets]
    ASG -->|MySQL 3306| DB[(RDS MySQL<br/>database subnets)]
    ASG -->|outbound only| NAT[NAT Gateway]
    NAT --> NET[Internet]
```

Region: `ap-south-1` (Mumbai), across two Availability Zones.

| Tier | Subnets | CIDR blocks |
|---|---|---|
| Public | 2 | `10.0.1.0/24`, `10.0.2.0/24` |
| Private (web) | 2 | `10.0.11.0/24`, `10.0.12.0/24` |
| Database | 2 | `10.0.21.0/24`, `10.0.22.0/24` |

## Modules

| Module | What it creates |
|---|---|
| `vpc` | VPC (`10.0.0.0/16`), subnets, route tables and NAT gateway |
| `security` | Security groups for the load balancer, web servers and database (MySQL allowed only from the web servers) |
| `alb` | Application Load Balancer, target group and HTTP listener |
| `asg` | Launch template (Amazon Linux 2023 with nginx), IAM role to read the database secret, and Auto Scaling group (2 servers, maximum 4) with rolling instance refresh |
| `rds` | Private, encrypted MySQL database with its password held in AWS Secrets Manager |

## Database connection

The web servers connect to the RDS database without any password in the code:

1. RDS creates the master password and stores it in AWS Secrets Manager (`manage_master_user_password`).
2. The web servers have an IAM role that can read only that one secret.
3. At boot, each server reads the secret, tests the connection to MySQL and shows the result on its page.

The security group allows port 3306 on the database only from the web server security group.

## Project structure

```
.
├── environments/
│   └── dev/          # entry point: calls the modules
└── modules/
    ├── vpc/
    ├── security/
    ├── alb/
    ├── asg/
    └── rds/
```

## How to run

You need Terraform, the AWS CLI and AWS credentials configured (`aws configure`).

```bash
cd environments/dev
terraform init
terraform validate
terraform plan
terraform apply
```

Get the load balancer address, wait about 5 minutes, then open it with `http://`. The page shows the server name and `database: CONNECTED`:

```bash
aws elbv2 describe-load-balancers --names zero-touch-alb --region ap-south-1 --query "LoadBalancers[0].DNSName" --output text
```

## Clean up

The NAT gateway, load balancer, EC2 instances and database cost money while they exist.

```bash
terraform destroy
```

This is a dev setup: destroying it deletes the database without a final snapshot.

## Screenshots

### Application served through the load balancer
![Application page](docs/app.png)

### Healthy targets
![Healthy targets](docs/targets.png)

## Possible improvements

- Add HTTPS with AWS Certificate Manager
- Add Auto Scaling policies
- Store Terraform state remotely in S3 with locking
- Add a `prod` environment
