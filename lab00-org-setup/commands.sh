#!/usr/bin/env bash
# Lab 00: Organization setup
# Commands that worked, in order. Reference only, not meant to run end to end.
# Account IDs live in ~/lab.env (outside the repo), loaded with: source ~/lab.env

# --- 1. Confirm who I am ---
aws sts get-caller-identity --profile mgmt

# --- 2. Confirm the organization exists and mgmt is the management account ---
# create-organization failed (AlreadyInOrganizationException) because the org already existed
aws organizations describe-organization --profile mgmt
aws organizations list-accounts --profile mgmt --query "Accounts[].[Name,Id,Status]" --output table

# --- 3. Repurpose existing member accounts (hit the account limit of 2) ---
aws organizations enable-aws-service-access --profile mgmt --service-principal account.amazonaws.com
aws account put-account-name --profile mgmt --account-id $SEC_ID --account-name lab-security
aws account put-account-name --profile mgmt --account-id $WORK_ID --account-name lab-workload

# Update root email for a member account (sends a one-time code to the new address)
aws account start-primary-email-update --profile mgmt --account-id $WORK_ID --primary-email <new-email>
aws account accept-primary-email-update --profile mgmt --account-id $WORK_ID --primary-email <new-email> --otp <code>

# --- 4. Create the workloads OU and move the workload account into it ---
echo "export ROOT_ID=$(aws organizations list-roots --profile mgmt --query 'Roots[0].Id' --output text)" >> ~/lab.env
echo "export OU_ID=$(aws organizations create-organizational-unit --profile mgmt --parent-id $ROOT_ID --name lab-workloads --query 'OrganizationalUnit.Id' --output text)" >> ~/lab.env
source ~/lab.env

# Check where the account currently sits before moving it
aws organizations list-parents --profile mgmt --child-id $WORK_ID
aws organizations move-account --profile mgmt --account-id $WORK_ID --source-parent-id <current-parent-id> --destination-parent-id $OU_ID

# Verify, then delete the old empty OU
aws organizations list-accounts-for-parent --profile mgmt --parent-id $OU_ID --query 'Accounts[].Name'
aws organizations delete-organizational-unit --profile mgmt --organizational-unit-id <old-ou-id>

# --- 5. Cross-account profiles (sec and work defined in ~/.aws/config) ---
aws sts get-caller-identity --profile sec --query Arn --output text
aws sts get-caller-identity --profile work --query Arn --output text

# --- 6. Check the budget (Budgets lives in us-east-1) ---
aws budgets describe-budgets --profile mgmt --region us-east-1 --account-id $MGMT_ID --query "Budgets[].[BudgetName,BudgetLimit.Amount,CalculatedSpend.ActualSpend.Amount]" --output table
