# Multi-Tier AWS Infrastructure

A multi-tier cloud setup on AWS using EC2, VPC, IAM, and CloudWatch.
Built and automated using Bash scripts and AWS CLI — no manual console clicks.

![AWS](https://img.shields.io/badge/AWS-EC2%20%7C%20VPC%20%7C%20IAM-orange?logo=amazon-aws)
![Bash](https://img.shields.io/badge/Shell-Bash-green)
![Status](https://img.shields.io/badge/Status-Complete-brightgreen)

---

## What This Project Does

- Creates a VPC with public and private subnets
- Launches EC2 instances in 3 layers: Web, App, and Database
- Sets up IAM roles so each server only has the access it needs
- Adds CloudWatch alarms that send alerts when CPU is too high
- Everything is done through scripts — no clicking in the console

---

## Architecture

![Architecture Diagram](screenshots/architecture.png)

The three layers:
- **Web Layer** — sits in the public subnet, open to the internet on port 80/443
- **App Layer** — sits in the private subnet, only the web server can reach it
- **DB Layer** — sits in a separate private subnet, only the app server can reach it

---

## Screenshots

### EC2 Instances Running
![EC2 Instances](screenshots/ec2-instances.png)

### CloudWatch Alarms
![CloudWatch Alarms](screenshots/cloudwatch-alarms.png)

---

## Technologies Used

| Tool | What it does in this project |
|------|------------------------------|
| AWS EC2 | Virtual servers for each layer |
| AWS VPC | Creates an isolated network |
| AWS IAM | Controls what each server can access |
| AWS CloudWatch | Monitors servers and sends alerts |
| AWS CLI | Runs AWS commands from terminal |
| Bash | Automates everything via scripts |

---

## Folder Structure

```
multi-tier-aws-infrastructure/
│
├── scripts/
│   ├── setup-vpc.sh          ← Creates VPC, subnets, security groups
│   ├── launch-ec2.sh         ← Starts EC2 servers in each layer
│   ├── configure-iam.sh      ← Sets up IAM roles for EC2
│   ├── setup-cloudwatch.sh   ← Adds CPU and status alarms
│   └── cleanup.sh            ← Deletes everything (saves AWS cost)
│
├── configs/
│   └── iam-policy.json       ← IAM permissions file
│
├── screenshots/
│   ├── architecture.png
│   ├── ec2-instances.png
│   └── cloudwatch-alarms.png
│
└── README.md
```

---

## How to Run

### Step 1 — Set up AWS CLI
```bash
aws configure
# Enter your Access Key, Secret Key, Region (e.g. ap-south-1)
```

### Step 2 — Clone this repo
```bash
git clone https://github.com/pranavmahajan/multi-tier-aws-infrastructure.git
cd multi-tier-aws-infrastructure
```

### Step 3 — Give scripts permission to run
```bash
chmod +x scripts/*.sh
```

### Step 4 — Run the scripts in order
```bash
./scripts/setup-vpc.sh
./scripts/launch-ec2.sh
./scripts/configure-iam.sh
./scripts/setup-cloudwatch.sh
```

### Step 5 — Clean up when done (avoid charges)
```bash
./scripts/cleanup.sh
```

---

## Simple Commands Reference

```bash
# Check your VPCs
aws ec2 describe-vpcs

# Check running EC2 instances
aws ec2 describe-instances --query 'Reservations[*].Instances[*].[InstanceId,State.Name,Tags[0].Value]' --output table

# Check CloudWatch alarms
aws cloudwatch describe-alarms --output table

# SSH into web server
ssh -i your-key.pem ec2-user@<web-server-public-ip>

# Stop all instances (to save cost)
aws ec2 stop-instances --instance-ids <id1> <id2> <id3>
```

---

## What I Learned

- How to design a 3-tier architecture with proper network separation
- How to write IAM policies that follow least-privilege (only give what's needed)
- How to use security groups to control traffic between layers
- How to set up CloudWatch alarms to get notified before problems get big
- How to automate AWS tasks using Bash and AWS CLI

---

## Author

**Pranav Mahajan** — Computer Engineering Student (TE), SSBT College  
[LinkedIn](https://linkedin.com/in/pranavmahajan) • [GitHub](https://github.com/pranavmahajan)
