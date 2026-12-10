# Policy JSON files live in policies/ and were written in the VS Code editor.

# --- 1. Policy files ---
mkdir -p policies
# policies/boundary.json       caps roles at s3, logs, cloudwatch
# policies/developer.json      CreateOnlyWithBoundary, NoTampering, ReadIam
# policies/lambda-trust.json   lets Lambda assume the role
# policies/bad.json            iam:PassRole + s3:* on * (for validate-policy)

# --- 2. Create the boundary in the workload account ---
aws iam create-policy --profile work --policy-name lab-boundary --policy-document file://policies/boundary.json --query Policy.Arn --output text

# --- 3. Create the developer user with the developer policy ---
aws iam create-user --profile work --user-name lab-dev
aws iam put-user-policy --profile work --user-name lab-dev --policy-name lab-dev --policy-document file://policies/developer.json

# Access key for lab-dev (secret shows once, never photograph or commit it)
aws iam create-access-key --profile work --user-name lab-dev --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text
aws configure --profile dev
# Order: key ID, secret, ca-central-1, json
aws sts get-caller-identity --profile dev --query Arn --output text

# If a key is exposed: delete it and issue a new one
aws iam delete-access-key --profile work --user-name lab-dev --access-key-id <exposed-key-id>

# Fix a bad region without redoing the keys
aws configure set region ca-central-1 --profile dev

# --- 4. Developer creates a role with the boundary (allowed) ---
aws iam create-role --profile dev --role-name lab-app-1 --assume-role-policy-document file://policies/lambda-trust.json --permissions-boundary arn:aws:iam::${WORK_ID}:policy/lab-boundary --query 'Role.[RoleName,PermissionsBoundary.PermissionsBoundaryArn]'

# --- 5. Test effective permissions ---
# With no identity policy, everything is implicitDeny (a boundary never grants)
aws iam list-attached-role-policies --profile work --role-name lab-app-1

# Attach a broad policy as the developer, then simulate again
aws iam attach-role-policy --profile dev --role-name lab-app-1 --policy-arn arn:aws:iam::aws:policy/AdministratorAccess
aws iam simulate-principal-policy --profile work --policy-source-arn arn:aws:iam::${WORK_ID}:role/lab-app-1 --action-names iam:CreateUser ec2:RunInstances s3:ListAllMyBuckets --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output table

# --- 6. Org-wide Access Analyzer run from the security account ---
aws organizations enable-aws-service-access --profile mgmt --service-principal access-analyzer.amazonaws.com
aws organizations register-delegated-administrator --profile mgmt --account-id $SEC_ID --service-principal access-analyzer.amazonaws.com
# Needed first, or create-analyzer fails with ConflictException
aws iam create-service-linked-role --profile mgmt --aws-service-name access-analyzer.amazonaws.com
aws accessanalyzer create-analyzer --profile sec --analyzer-name lab-org --type ORGANIZATION

# --- 7. Validate a risky policy ---
aws accessanalyzer validate-policy --profile sec --policy-type IDENTITY_POLICY --policy-document file://policies/bad.json --query 'findings[].[findingType,issueCode]' --output table

# --- 8. Cleanup ---
aws iam detach-role-policy --profile work --role-name lab-app-1 --policy-arn arn:aws:iam::aws:policy/AdministratorAccess
aws iam delete-role --profile work --role-name lab-app-1
KEY=$(aws iam list-access-keys --profile work --user-name lab-dev --query 'AccessKeyMetadata[0].AccessKeyId' --output text)
aws iam delete-access-key --profile work --user-name lab-dev --access-key-id $KEY
aws iam delete-user-policy --profile work --user-name lab-dev --policy-name lab-dev
aws iam delete-user --profile work --user-name lab-dev

# Confirm the user is gone (expect NoSuchEntity)
aws iam list-access-keys --profile work --user-name lab-dev

# Remove the local dev profile, then check
grep -n "dev" ~/.aws/config ~/.aws/credentials
aws configure list-profiles