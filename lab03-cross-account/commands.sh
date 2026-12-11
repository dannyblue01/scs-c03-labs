# Lab 03: Cross-account roles
# Trust policy is in policies/auditor-trust.json

# Create the auditor role in the workload account and give it read-only access
aws iam create-role --profile work --role-name lab-auditor --assume-role-policy-document file://policies/auditor-trust.json --query Role.Arn --output text
aws iam attach-role-policy --profile work --role-name lab-auditor --policy-arn arn:aws:iam::aws:policy/SecurityAudit
echo "export AUDITOR_ARN=arn:aws:iam::${WORK_ID}:role/lab-auditor" >> ~/lab.env

# Apply a fixed trust policy (needed after the SetSourceIdentity error)
aws iam update-assume-role-policy --profile work --role-name lab-auditor --policy-document file://policies/auditor-trust.json

# Test A: no external ID (should fail)
aws sts assume-role --profile sec --role-arn $AUDITOR_ARN --role-session-name test1

# Test B: assume properly and load the temporary credentials
CREDS=$(aws sts assume-role --profile sec --role-arn $AUDITOR_ARN --role-session-name daniel-audit --external-id lab-ext-7731 --source-identity daniel --query Credentials --output json)
export AWS_ACCESS_KEY_ID=$(echo "$CREDS" | jq -r .AccessKeyId)
export AWS_SECRET_ACCESS_KEY=$(echo "$CREDS" | jq -r .SecretAccessKey)
export AWS_SESSION_TOKEN=$(echo "$CREDS" | jq -r .SessionToken)
export AWS_DEFAULT_REGION=ca-central-1
aws sts get-caller-identity --query Arn --output text

# Test C: read works, write fails
aws iam list-roles --query 'Roles[].RoleName' --output text
aws s3 mb s3://lab-should-fail-$RANDOM

# Drop the role and go back to normal
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN AWS_DEFAULT_REGION

# Find the AssumeRole in CloudTrail
aws cloudtrail lookup-events --profile work --lookup-attributes AttributeKey=EventName,AttributeValue=AssumeRole --max-results 5 --query 'Events[].CloudTrailEvent' --output text | jq '{caller: .userIdentity.arn, sessionName: .requestParameters.roleSessionName, sourceIdentity: .requestParameters.sourceIdentity}'

# Add an outside account to trigger an Access Analyzer finding
# (111122223333 was rejected, so I used a real AWS-owned account)
jq --arg sec "arn:aws:iam::${SEC_ID}:root" '.Statement[0].Principal.AWS = [$sec, "arn:aws:iam::985666609251:root"]' policies/auditor-trust.json > policies/auditor-trust-external.json
aws iam update-assume-role-policy --profile work --role-name lab-auditor --policy-document file://policies/auditor-trust-external.json

ANALYZER=$(aws accessanalyzer list-analyzers --profile sec --query 'analyzers[0].arn' --output text)
aws accessanalyzer list-findings --profile sec --analyzer-arn $ANALYZER --query 'findings[?status==`ACTIVE`].[resourceType,resource,principal.AWS]' --output text

# Undo: put the original trust policy back
aws iam update-assume-role-policy --profile work --role-name lab-auditor --policy-document file://policies/auditor-trust.json