#!/bin/bash
# ============================================================
# setup-cloudwatch.sh - Creates CloudWatch alarms for EC2
# Author: Pranav Mahajan
# ============================================================

set -e
source /tmp/infra-ids.env

REGION="ap-south-1"
SNS_EMAIL="pm6414341@gmail.com"   # Replace with your email
PROJECT_TAG="multi-tier-infra"

echo "========================================"
echo " Setting Up CloudWatch Monitoring"
echo "========================================"

# ─── SNS TOPIC ───────────────────────────────────────────────
echo "[1/4] Creating SNS topic for alerts..."
SNS_ARN=$(aws sns create-topic \
  --name "${PROJECT_TAG}-alerts" \
  --query 'TopicArn' --output text)
aws sns subscribe \
  --topic-arn $SNS_ARN \
  --protocol email \
  --notification-endpoint $SNS_EMAIL
echo "    ✓ SNS topic: $SNS_ARN"
echo "    ⚠️  Check email to confirm SNS subscription!"

# ─── ALARMS FOR EACH INSTANCE ────────────────────────────────
for INSTANCE_ID in $WEB_INSTANCE $APP_INSTANCE $DB_INSTANCE; do

  TIER=$(aws ec2 describe-tags \
    --filters "Name=resource-id,Values=$INSTANCE_ID" "Name=key,Values=Tier" \
    --query 'Tags[0].Value' --output text)

  echo "[2/4] Creating alarms for $TIER instance ($INSTANCE_ID)..."

  # CPU High alarm
  aws cloudwatch put-metric-alarm \
    --alarm-name "${PROJECT_TAG}-${TIER}-cpu-high" \
    --alarm-description "CPU > 80% for 5 minutes on $TIER tier" \
    --metric-name CPUUtilization \
    --namespace AWS/EC2 \
    --statistic Average \
    --period 300 \
    --threshold 80 \
    --comparison-operator GreaterThanThreshold \
    --evaluation-periods 2 \
    --dimensions Name=InstanceId,Value=$INSTANCE_ID \
    --alarm-actions $SNS_ARN \
    --ok-actions $SNS_ARN
  echo "    ✓ CPU alarm set (threshold: 80%)"

  # Status check alarm
  aws cloudwatch put-metric-alarm \
    --alarm-name "${PROJECT_TAG}-${TIER}-status-check" \
    --alarm-description "Status check failed on $TIER tier" \
    --metric-name StatusCheckFailed \
    --namespace AWS/EC2 \
    --statistic Maximum \
    --period 60 \
    --threshold 1 \
    --comparison-operator GreaterThanOrEqualToThreshold \
    --evaluation-periods 2 \
    --dimensions Name=InstanceId,Value=$INSTANCE_ID \
    --alarm-actions $SNS_ARN
  echo "    ✓ Status check alarm set"

done

# ─── CLOUDWATCH DASHBOARD ────────────────────────────────────
echo "[3/4] Creating CloudWatch dashboard..."
DASHBOARD_BODY=$(cat configs/cloudwatch-alarm.json \
  | sed "s/WEB_INSTANCE_PLACEHOLDER/$WEB_INSTANCE/g" \
  | sed "s/APP_INSTANCE_PLACEHOLDER/$APP_INSTANCE/g" \
  | sed "s/DB_INSTANCE_PLACEHOLDER/$DB_INSTANCE/g")

aws cloudwatch put-dashboard \
  --dashboard-name "${PROJECT_TAG}-dashboard" \
  --dashboard-body "$DASHBOARD_BODY"
echo "    ✓ Dashboard created: ${PROJECT_TAG}-dashboard"

echo ""
echo "========================================"
echo " ✅ CloudWatch Setup Complete!"
echo " Dashboard: https://${REGION}.console.aws.amazon.com/cloudwatch"
echo "========================================"
