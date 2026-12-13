# Lab 06: CloudTrail and alarms

# Names and IDs
echo "export ORG_ID=$(aws organizations describe-organization --profile mgmt --query Organization.Id --output text)" >> ~/lab.env
echo "export TRAIL_BUCKET=lab-trail-${SEC_ID}" >> ~/lab.env
echo "export TRAIL_ARN=arn:aws:cloudtrail:${REGION}:${MGMT_ID}:trail/lab-org-trail" >> ~/lab.env

# Let CloudTrail work across the organization
aws organizations enable-aws-service-access --profile mgmt --service-principal cloudtrail.amazonaws.com

# Log archive bucket in the security account
aws s3api create-bucket --profile sec --bucket $TRAIL_BUCKET --create-bucket-configuration LocationConstraint=$REGION
aws s3api put-public-access-block --profile sec --bucket $TRAIL_BUCKET --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-policy --profile sec --bucket $TRAIL_BUCKET --policy file://policies/trail-bucket-policy.json

# Log group and the role CloudTrail uses to write to it
aws logs create-log-group --profile mgmt --log-group-name lab-org-trail
aws logs put-retention-policy --profile mgmt --log-group-name lab-org-trail --retention-in-days 7
aws iam create-role --profile mgmt --role-name lab-ct-to-cwl --assume-role-policy-document file://policies/cloudtrail-trust.json
aws iam put-role-policy --profile mgmt --role-name lab-ct-to-cwl --policy-name logs --policy-document file://policies/cloudtrail-to-logs.json

# Create and start the organization trail
aws cloudtrail create-trail --profile mgmt --name lab-org-trail --s3-bucket-name $TRAIL_BUCKET --is-organization-trail --is-multi-region-trail --enable-log-file-validation --cloud-watch-logs-log-group-arn "arn:aws:logs:${REGION}:${MGMT_ID}:log-group:lab-org-trail:*" --cloud-watch-logs-role-arn arn:aws:iam::${MGMT_ID}:role/lab-ct-to-cwl
aws cloudtrail start-logging --profile mgmt --name lab-org-trail

# Metric filter, email topic and alarm
aws logs put-metric-filter --profile mgmt --log-group-name lab-org-trail --filter-name lab-unauthorized --filter-pattern '{ ($.errorCode = "*UnauthorizedOperation") || ($.errorCode = "AccessDenied*") }' --metric-transformations metricName=UnauthorizedCalls,metricNamespace=LabSecurity,metricValue=1
echo "export TOPIC_ARN=$(aws sns create-topic --profile mgmt --name lab-alerts --query TopicArn --output text)" >> ~/lab.env
aws sns subscribe --profile mgmt --topic-arn $TOPIC_ARN --protocol email --notification-endpoint <your-email>
aws cloudwatch put-metric-alarm --profile mgmt --alarm-name lab-unauthorized-calls --namespace LabSecurity --metric-name UnauthorizedCalls --statistic Sum --period 300 --evaluation-periods 1 --threshold 3 --comparison-operator GreaterThanOrEqualToThreshold --treat-missing-data notBreaching --alarm-actions $TOPIC_ARN

# Trigger the alarm with five denied calls
for i in 1 2 3 4 5; do aws ec2 describe-vpcs --profile work --region us-west-2 > /dev/null 2>&1; done

# Validate the logs (needs --account-id, run as sec)
aws cloudtrail validate-logs --profile sec --trail-arn $TRAIL_ARN --account-id $WORK_ID --start-time $(date -u -v-2H +%Y-%m-%dT%H:%M:%SZ)

# Should fail: workload account trying to stop the trail
aws cloudtrail stop-logging --profile work --name $TRAIL_ARN