#!/bin/bash
# ============================================================
# cleanup.sh - Tears down ALL resources to avoid AWS charges
# Author: Pranav Mahajan
# WARNING: This deletes everything. Use with caution!
# ============================================================

source /tmp/infra-ids.env
REGION="ap-south-1"

echo "========================================"
echo " ⚠️  Cleaning Up All AWS Resources"
echo " This will DELETE everything!"
echo "========================================"
read -p "Are you sure? (yes/no): " CONFIRM
[[ "$CONFIRM" != "yes" ]] && echo "Aborted." && exit 0

echo "[1] Terminating EC2 instances..."
aws ec2 terminate-instances \
  --instance-ids $WEB_INSTANCE $APP_INSTANCE $DB_INSTANCE
aws ec2 wait instance-terminated \
  --instance-ids $WEB_INSTANCE $APP_INSTANCE $DB_INSTANCE
echo "    ✓ Instances terminated"

echo "[2] Deleting NAT Gateway..."
aws ec2 delete-nat-gateway --nat-gateway-id $NAT_GW_ID
echo "    Waiting for NAT GW deletion..."
sleep 60
aws ec2 release-address --allocation-id $EIP_ALLOC
echo "    ✓ NAT Gateway deleted, EIP released"

echo "[3] Detaching and deleting Internet Gateway..."
aws ec2 detach-internet-gateway --internet-gateway-id $IGW_ID --vpc-id $VPC_ID
aws ec2 delete-internet-gateway --internet-gateway-id $IGW_ID
echo "    ✓ IGW deleted"

echo "[4] Deleting Security Groups..."
aws ec2 delete-security-group --group-id $WEB_SG
aws ec2 delete-security-group --group-id $APP_SG
aws ec2 delete-security-group --group-id $DB_SG
echo "    ✓ Security groups deleted"

echo "[5] Deleting Subnets..."
aws ec2 delete-subnet --subnet-id $PUBLIC_SUBNET_ID
aws ec2 delete-subnet --subnet-id $PRIVATE_SUBNET_ID
aws ec2 delete-subnet --subnet-id $DB_SUBNET_ID
echo "    ✓ Subnets deleted"

echo "[6] Deleting VPC..."
aws ec2 delete-vpc --vpc-id $VPC_ID
echo "    ✓ VPC deleted"

echo ""
echo "========================================"
echo " ✅ All resources deleted. No charges!"
echo "========================================"
