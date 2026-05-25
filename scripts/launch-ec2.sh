#!/bin/bash
# ============================================================
# launch-ec2.sh - Launches EC2 instances for each tier
# Author: Pranav Mahajan
# ============================================================

set -e

source /tmp/infra-ids.env

REGION="ap-south-1"
AMI_ID="ami-0f58b397bc5c1f2e8"   # Amazon Linux 2 (ap-south-1)
INSTANCE_TYPE="t2.micro"
KEY_NAME="your-key-pair"          # Replace with your key pair name
PROJECT_TAG="multi-tier-infra"

echo "========================================"
echo " Launching EC2 Instances"
echo "========================================"

# ─── WEB TIER ────────────────────────────────────────────────
echo "[1/3] Launching Web Server (public subnet)..."
WEB_INSTANCE=$(aws ec2 run-instances \
  --image-id $AMI_ID \
  --instance-type $INSTANCE_TYPE \
  --key-name $KEY_NAME \
  --subnet-id $PUBLIC_SUBNET_ID \
  --security-group-ids $WEB_SG \
  --user-data file://configs/web-userdata.sh \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PROJECT_TAG}-web},{Key=Tier,Value=web}]" \
  --query 'Instances[0].InstanceId' \
  --output text)
echo "    ✓ Web instance: $WEB_INSTANCE"

# ─── APP TIER ────────────────────────────────────────────────
echo "[2/3] Launching App Server (private subnet)..."
APP_INSTANCE=$(aws ec2 run-instances \
  --image-id $AMI_ID \
  --instance-type $INSTANCE_TYPE \
  --key-name $KEY_NAME \
  --subnet-id $PRIVATE_SUBNET_ID \
  --security-group-ids $APP_SG \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PROJECT_TAG}-app},{Key=Tier,Value=app}]" \
  --query 'Instances[0].InstanceId' \
  --output text)
echo "    ✓ App instance: $APP_INSTANCE"

# ─── DB TIER ─────────────────────────────────────────────────
echo "[3/3] Launching DB Server (private subnet)..."
DB_INSTANCE=$(aws ec2 run-instances \
  --image-id $AMI_ID \
  --instance-type $INSTANCE_TYPE \
  --key-name $KEY_NAME \
  --subnet-id $DB_SUBNET_ID \
  --security-group-ids $DB_SG \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PROJECT_TAG}-db},{Key=Tier,Value=db}]" \
  --query 'Instances[0].InstanceId' \
  --output text)
echo "    ✓ DB instance: $DB_INSTANCE"

echo ""
echo "Waiting for instances to be running..."
aws ec2 wait instance-running \
  --instance-ids $WEB_INSTANCE $APP_INSTANCE $DB_INSTANCE
echo "✅ All instances are running!"

# Save instance IDs
cat >> /tmp/infra-ids.env << EOF
WEB_INSTANCE=$WEB_INSTANCE
APP_INSTANCE=$APP_INSTANCE
DB_INSTANCE=$DB_INSTANCE
EOF

# Show public IP of web server
WEB_IP=$(aws ec2 describe-instances \
  --instance-ids $WEB_INSTANCE \
  --query 'Reservations[0].Instances[0].PublicIpAddress' \
  --output text)

echo ""
echo "========================================"
echo " ✅ EC2 Launch Complete!"
echo " Web Server Public IP: $WEB_IP"
echo " SSH: ssh -i $KEY_NAME.pem ec2-user@$WEB_IP"
echo "========================================"
