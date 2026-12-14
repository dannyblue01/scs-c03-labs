# Lab 07: GuardDuty auto-response

# Make the security account the GuardDuty admin
aws guardduty enable-organization-admin-account --profile mgmt --admin-account-id $SEC_ID

# Find or create the detector in the security account
GD=$(aws guardduty list-detectors --profile sec --query 'DetectorIds[0]' --output text)
if [ "$GD" = "None" ]; then GD=$(aws guardduty create-detector --profile sec --enable --query DetectorId --output text); fi
echo "export GD_DET=$GD" >> ~/lab.env

# Turn GuardDuty on for every account
aws guardduty update-organization-configuration --profile sec --detector-id $GD_DET --auto-enable-organization-members ALL

# Sample findings
aws guardduty create-sample-findings --profile sec --detector-id $GD_DET --finding-types 'UnauthorizedAccess:EC2/SSHBruteForce' 'Backdoor:EC2/C&CActivity.B!DNS'

# Quarantine security group with no rules
echo "export VPC_ID=$(aws ec2 describe-vpcs --profile work --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text)" >> ~/lab.env
aws ec2 create-security-group --profile work --group-name lab-quarantine --description 'No traffic in or out' --vpc-id $VPC_ID
aws ec2 revoke-security-group-egress --profile work --group-id $QSG --ip-permissions '[{"IpProtocol":"-1","IpRanges":[{"CidrIp":"0.0.0.0/0"}]}]'

# Lambda role and function
zip isolate.zip isolate.py
aws iam create-role --profile work --role-name lab-ir-lambda --assume-role-policy-document file://../lab01-boundaries/policies/lambda-trust.json
aws iam put-role-policy --profile work --role-name lab-ir-lambda --policy-name ir --policy-document file://policies/lambda-ir.json
aws lambda create-function --profile work --function-name lab-isolate --runtime python3.12 --handler isolate.handler --zip-file fileb://isolate.zip --role arn:aws:iam::${WORK_ID}:role/lab-ir-lambda --timeout 60 --environment "Variables={QUARANTINE_SG=$QSG}"

# EventBridge rule that calls the Lambda
RULE_ARN=$(aws events put-rule --profile work --name lab-gd-ec2 --event-pattern file://policies/event-pattern.json --query RuleArn --output text)
aws lambda add-permission --profile work --function-name lab-isolate --statement-id eventbridge --action lambda:InvokeFunction --principal events.amazonaws.com --source-arn $RULE_ARN
aws events put-targets --profile work --rule lab-gd-ec2 --targets Id=1,Arn=$FN_ARN

# Launch the test instance
AMI=$(aws ssm get-parameter --profile work --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text)
aws ec2 run-instances --profile work --image-id $AMI --instance-type t3.micro --user-data file://userdata.sh --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=lab-victim}]'

# Wait for the finding
aws guardduty list-findings --profile sec --detector-id $GD_DET --finding-criteria "{\"Criterion\":{\"resource.instanceDetails.instanceId\":{\"Eq\":[\"$IID\"]}}}"