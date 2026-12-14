# Lab 08: Config and Security Hub

# Config service role and bucket
aws iam create-service-linked-role --profile work --aws-service-name config.amazonaws.com
aws s3api create-bucket --profile work --bucket $CFG_BUCKET --create-bucket-configuration LocationConstraint=$REGION
aws s3api put-bucket-policy --profile work --bucket $CFG_BUCKET --policy file://policies/config-bucket-policy.json

# Start the Config recorder
aws configservice put-configuration-recorder --profile work --configuration-recorder name=default,roleARN=arn:aws:iam::${WORK_ID}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig --recording-group file://policies/recording-group.json
aws configservice put-delivery-channel --profile work --delivery-channel name=default,s3BucketName=$CFG_BUCKET
aws configservice start-configuration-recorder --profile work --configuration-recorder-name default

# Rule and automatic fix
aws configservice put-config-rule --profile work --config-rule file://policies/config-rule.json
aws iam create-role --profile work --role-name lab-remediate --assume-role-policy-document file://policies/ssm-trust.json
aws iam put-role-policy --profile work --role-name lab-remediate --policy-name sg --policy-document file://policies/remediate-sg.json
aws configservice put-remediation-configurations --profile work --remediation-configurations file://policies/remediation.json

# Break the rule on purpose (group already existed, so I looked up its ID)
BAD_SG=$(aws ec2 describe-security-groups --profile work --filters Name=group-name,Values=lab-open-ssh --query 'SecurityGroups[0].GroupId' --output text)
aws ec2 authorize-security-group-ingress --profile work --group-id $BAD_SG --protocol tcp --port 22 --cidr 0.0.0.0/0

# Watch it get caught and fixed
aws configservice describe-remediation-execution-status --profile work --config-rule-name lab-restricted-ssh --query 'RemediationExecutionStatuses[].[ResourceKey.resourceId,State]' --output text
aws ec2 describe-security-groups --profile work --group-ids $BAD_SG --query 'SecurityGroups[0].IpPermissions'

# Security Hub
aws securityhub enable-organization-admin-account --profile mgmt --admin-account-id $SEC_ID
aws securityhub enable-security-hub --profile sec --enable-default-standards
aws securityhub update-organization-configuration --profile sec --auto-enable
aws securityhub create-members --profile sec --account-details AccountId=$WORK_ID
aws guardduty create-sample-findings --profile sec --detector-id $GD_DET --finding-types 'UnauthorizedAccess:EC2/SSHBruteForce'
aws securityhub get-findings --profile sec --max-items 10 --filters '{"ProductName":[{"Value":"GuardDuty","Comparison":"EQUALS"}]}' --query 'Findings[].[AwsAccountId,Types[0],Severity.Label]' --output table

# Cleanup (SCP detached first, re-attached at the end)
aws organizations detach-policy --profile mgmt --policy-id $SCP_ID --target-id $OU_ID
aws configservice delete-remediation-configuration --profile work --config-rule-name lab-restricted-ssh
aws configservice delete-config-rule --profile work --config-rule-name lab-restricted-ssh
aws configservice stop-configuration-recorder --profile work --configuration-recorder-name default
aws configservice delete-delivery-channel --profile work --delivery-channel-name default
aws configservice delete-configuration-recorder --profile work --configuration-recorder-name default
aws s3 rm s3://$CFG_BUCKET --recursive --profile work
aws s3api delete-bucket --profile work --bucket $CFG_BUCKET
aws iam delete-role-policy --profile work --role-name lab-remediate --policy-name sg
aws iam delete-role --profile work --role-name lab-remediate
aws ec2 delete-security-group --profile work --group-id $BAD_SG
aws securityhub disable-organization-admin-account --profile mgmt --admin-account-id $SEC_ID
aws securityhub disassociate-members --profile sec --account-ids $WORK_ID
aws securityhub delete-members --profile sec --account-ids $WORK_ID
aws securityhub disable-security-hub --profile work
aws securityhub disable-security-hub --profile sec
aws organizations attach-policy --profile mgmt --policy-id $SCP_ID --target-id $OU_ID