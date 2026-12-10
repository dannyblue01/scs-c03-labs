# Lab 02: SCP guardrails

# Turn on SCPs at the root (was already on: PolicyTypeAlreadyEnabledException)
aws organizations enable-policy-type --profile mgmt --root-id $ROOT_ID --policy-type SERVICE_CONTROL_POLICY

# Create the SCP from policies/scp-guardrails.json and save its ID
aws organizations create-policy --profile mgmt --name lab-guardrails --type SERVICE_CONTROL_POLICY --description 'Protect security tooling, restrict regions' --content file://policies/scp-guardrails.json --query 'Policy.PolicySummary.Id' --output text

# Attach it to the workloads OU and confirm
aws organizations attach-policy --profile mgmt --policy-id $SCP_ID --target-id $OU_ID
aws organizations list-policies-for-target --profile mgmt --target-id $OU_ID --filter SERVICE_CONTROL_POLICY --query 'Policies[].Name'

# Test 1: approved region, workload (should work)
aws ec2 describe-vpcs --profile work --region ca-central-1 --query 'Vpcs[].VpcId'

# Test 2: blocked region, workload (should fail)
aws ec2 describe-vpcs --profile work --region us-west-2

# Test 3: stop logging, workload (should fail with AccessDenied, not TrailNotFound)
aws cloudtrail stop-logging --profile work --name lab-anything

# Test 4: management account (should work, SCPs don't apply)
aws ec2 describe-vpcs --profile mgmt --region us-west-2 --query 'Vpcs[].VpcId'

# Test 5: security account (should work, it's outside the OU)
aws ec2 describe-vpcs --profile sec --region us-west-2 --query 'Vpcs[].VpcId'