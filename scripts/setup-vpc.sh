#!/bin/bash
# ============================================================
# setup-vpc.sh - Creates VPC, subnets, IGW, route tables
# Author: Pranav Mahajan
# ============================================================

set -e  # Exit on any error

# ─── CONFIG ──────────────────────────────────────────────────
REGION="ap-south-1"
VPC_CIDR="10.0.0.0/16"
PUBLIC_SUBNET_CIDR="10.0.1.0/24"
PRIVATE_SUBNET_CIDR="10.0.2.0/24"
DB_SUBNET_CIDR="10.0.3.0/24"
AZ1="${REGION}a"
AZ2="${REGION}b"
PROJECT_TAG="multi-tier-infra"

echo "========================================"
echo " Multi-Tier AWS VPC Setup"
echo " Region: $REGION"
echo "========================================"

# ─── CREATE VPC ──────────────────────────────────────────────
echo "[1/8] Creating VPC..."
VPC_ID=$(aws ec2 create-vpc \
  --cidr-block $VPC_CIDR \
  --region $REGION \
  --query 'Vpc.VpcId' \
  --output text)

aws ec2 create-tags --resources $VPC_ID \
  --tags Key=Name,Value="${PROJECT_TAG}-vpc" Key=Project,Value=$PROJECT_TAG
aws ec2 modify-vpc-attribute --vpc-id $VPC_ID --enable-dns-hostnames
echo "    ✓ VPC created: $VPC_ID"

# ─── CREATE SUBNETS ──────────────────────────────────────────
echo "[2/8] Creating subnets..."

PUBLIC_SUBNET_ID=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block $PUBLIC_SUBNET_CIDR \
  --availability-zone $AZ1 \
  --query 'Subnet.SubnetId' \
  --output text)
aws ec2 create-tags --resources $PUBLIC_SUBNET_ID \
  --tags Key=Name,Value="${PROJECT_TAG}-public-subnet"
aws ec2 modify-subnet-attribute --subnet-id $PUBLIC_SUBNET_ID --map-public-ip-on-launch
echo "    ✓ Public subnet: $PUBLIC_SUBNET_ID"

PRIVATE_SUBNET_ID=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block $PRIVATE_SUBNET_CIDR \
  --availability-zone $AZ1 \
  --query 'Subnet.SubnetId' \
  --output text)
aws ec2 create-tags --resources $PRIVATE_SUBNET_ID \
  --tags Key=Name,Value="${PROJECT_TAG}-private-subnet"
echo "    ✓ Private subnet: $PRIVATE_SUBNET_ID"

DB_SUBNET_ID=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block $DB_SUBNET_CIDR \
  --availability-zone $AZ2 \
  --query 'Subnet.SubnetId' \
  --output text)
aws ec2 create-tags --resources $DB_SUBNET_ID \
  --tags Key=Name,Value="${PROJECT_TAG}-db-subnet"
echo "    ✓ DB subnet: $DB_SUBNET_ID"

# ─── INTERNET GATEWAY ────────────────────────────────────────
echo "[3/8] Creating Internet Gateway..."
IGW_ID=$(aws ec2 create-internet-gateway \
  --query 'InternetGateway.InternetGatewayId' \
  --output text)
aws ec2 attach-internet-gateway --internet-gateway-id $IGW_ID --vpc-id $VPC_ID
aws ec2 create-tags --resources $IGW_ID \
  --tags Key=Name,Value="${PROJECT_TAG}-igw"
echo "    ✓ IGW created and attached: $IGW_ID"

# ─── NAT GATEWAY ─────────────────────────────────────────────
echo "[4/8] Creating NAT Gateway (for private subnet outbound)..."
EIP_ALLOC=$(aws ec2 allocate-address --domain vpc --query 'AllocationId' --output text)
NAT_GW_ID=$(aws ec2 create-nat-gateway \
  --subnet-id $PUBLIC_SUBNET_ID \
  --allocation-id $EIP_ALLOC \
  --query 'NatGateway.NatGatewayId' \
  --output text)
aws ec2 create-tags --resources $NAT_GW_ID \
  --tags Key=Name,Value="${PROJECT_TAG}-nat-gw"
echo "    ✓ NAT Gateway: $NAT_GW_ID (waiting for available state...)"
aws ec2 wait nat-gateway-available --nat-gateway-ids $NAT_GW_ID
echo "    ✓ NAT Gateway is available"

# ─── ROUTE TABLES ────────────────────────────────────────────
echo "[5/8] Configuring route tables..."

# Public route table
PUBLIC_RT=$(aws ec2 create-route-table --vpc-id $VPC_ID \
  --query 'RouteTable.RouteTableId' --output text)
aws ec2 create-route --route-table-id $PUBLIC_RT \
  --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW_ID
aws ec2 associate-route-table --route-table-id $PUBLIC_RT --subnet-id $PUBLIC_SUBNET_ID
aws ec2 create-tags --resources $PUBLIC_RT \
  --tags Key=Name,Value="${PROJECT_TAG}-public-rt"
echo "    ✓ Public route table: $PUBLIC_RT"

# Private route table (via NAT)
PRIVATE_RT=$(aws ec2 create-route-table --vpc-id $VPC_ID \
  --query 'RouteTable.RouteTableId' --output text)
aws ec2 create-route --route-table-id $PRIVATE_RT \
  --destination-cidr-block 0.0.0.0/0 --nat-gateway-id $NAT_GW_ID
aws ec2 associate-route-table --route-table-id $PRIVATE_RT --subnet-id $PRIVATE_SUBNET_ID
aws ec2 create-tags --resources $PRIVATE_RT \
  --tags Key=Name,Value="${PROJECT_TAG}-private-rt"
echo "    ✓ Private route table: $PRIVATE_RT"

# ─── SECURITY GROUPS ─────────────────────────────────────────
echo "[6/8] Creating security groups..."

# Web tier - allow HTTP/HTTPS from internet
WEB_SG=$(aws ec2 create-security-group \
  --group-name "${PROJECT_TAG}-web-sg" \
  --description "Web tier - HTTP/HTTPS from internet" \
  --vpc-id $VPC_ID --query 'GroupId' --output text)
aws ec2 authorize-security-group-ingress --group-id $WEB_SG \
  --protocol tcp --port 80 --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --group-id $WEB_SG \
  --protocol tcp --port 443 --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --group-id $WEB_SG \
  --protocol tcp --port 22 --cidr 0.0.0.0/0
echo "    ✓ Web SG: $WEB_SG"

# App tier - allow traffic only from web tier
APP_SG=$(aws ec2 create-security-group \
  --group-name "${PROJECT_TAG}-app-sg" \
  --description "App tier - traffic from web tier only" \
  --vpc-id $VPC_ID --query 'GroupId' --output text)
aws ec2 authorize-security-group-ingress --group-id $APP_SG \
  --protocol tcp --port 8080 --source-group $WEB_SG
aws ec2 authorize-security-group-ingress --group-id $APP_SG \
  --protocol tcp --port 22 --source-group $WEB_SG
echo "    ✓ App SG: $APP_SG"

# DB tier - allow traffic only from app tier
DB_SG=$(aws ec2 create-security-group \
  --group-name "${PROJECT_TAG}-db-sg" \
  --description "DB tier - traffic from app tier only" \
  --vpc-id $VPC_ID --query 'GroupId' --output text)
aws ec2 authorize-security-group-ingress --group-id $DB_SG \
  --protocol tcp --port 3306 --source-group $APP_SG
echo "    ✓ DB SG: $DB_SG"

# ─── SAVE RESOURCE IDs ───────────────────────────────────────
echo "[7/8] Saving resource IDs..."
cat > /tmp/infra-ids.env << EOF
VPC_ID=$VPC_ID
PUBLIC_SUBNET_ID=$PUBLIC_SUBNET_ID
PRIVATE_SUBNET_ID=$PRIVATE_SUBNET_ID
DB_SUBNET_ID=$DB_SUBNET_ID
IGW_ID=$IGW_ID
NAT_GW_ID=$NAT_GW_ID
EIP_ALLOC=$EIP_ALLOC
WEB_SG=$WEB_SG
APP_SG=$APP_SG
DB_SG=$DB_SG
EOF
echo "    ✓ Resource IDs saved to /tmp/infra-ids.env"

echo ""
echo "========================================"
echo " ✅ VPC Setup Complete!"
echo " Run: ./launch-ec2.sh to provision EC2"
echo "========================================"
