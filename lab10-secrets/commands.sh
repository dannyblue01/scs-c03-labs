# Lab 10: Secrets Manager

# Secret encrypted with the shared Lab 4 key
PW=$(openssl rand -base64 18)
SECRET_ARN=$(aws secretsmanager create-secret --profile sec --name lab/db-creds --kms-key-id $KEY_ARN --secret-string "{\"username\":\"app\",\"password\":\"$PW\"}" --query ARN --output text)
unset PW
echo "export SECRET_ARN=$SECRET_ARN" >> ~/lab.env

# Same secret with the AWS managed key
SECRET2_ARN=$(aws secretsmanager create-secret --profile sec --name lab/db-creds-default --secret-string '{"username":"app","password":"not-real"}' --query ARN --output text)
echo "export SECRET2_ARN=$SECRET2_ARN" >> ~/lab.env

# Check and attach the resource policy to both
aws secretsmanager validate-resource-policy --profile sec --resource-policy file://policies/secret-policy.json
for s in $SECRET_ARN $SECRET2_ARN; do aws secretsmanager put-resource-policy --profile sec --secret-id $s --resource-policy file://policies/secret-policy.json --block-public-policy --query Name --output text; done

# Works: customer managed key
aws secretsmanager get-secret-value --profile work --secret-id $SECRET_ARN --query SecretString --output text | jq 'keys'

# Fails: AWS managed key
aws secretsmanager get-secret-value --profile work --secret-id $SECRET2_ARN

# Who read the secrets
aws cloudtrail lookup-events --profile sec --lookup-attributes AttributeKey=EventName,AttributeValue=GetSecretValue --max-results 5 --query 'Events[].CloudTrailEvent' --output text | jq '{who: .userIdentity.arn, secret: .requestParameters.secretId, error: .errorCode}'

# Cleanup
aws secretsmanager delete-secret --profile sec --secret-id $SECRET_ARN --force-delete-without-recovery
aws secretsmanager delete-secret --profile sec --secret-id $SECRET2_ARN --force-delete-without-recovery