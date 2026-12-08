# Lab 00: Organization setup

## What I did

I set up the multi-account structure the rest of the labs i will work on depend on. My management account (pathseeker_general) already had an organization from June that i had created, so instead of creating a new one I worked with what was there.

- Repurposed two existing member accounts as lab-security and lab-workload
- Updated the root email on the member accounts from the management account
- Created a lab-workloads OU and moved the workload account into it
- Deleted the old empty OU
- Set up `sec` and `work` CLI profiles that assume OrganizationAccountAccessRole from my mgmt profile
- Confirmed a $10 monthly budget is in place before turning on paid services

## What broke

- `create-organization` failed with AlreadyInOrganizationException because the org already existed.
- `create-account` failed with ACCOUNT_NUMBER_LIMIT_EXCEEDED. Service Quotas showed my org was capped at 2 accounts, well below the AWS default of 10. I requested aws increase this to the 10 accounts minimum
- `move-account` returned AccountNotFoundException even though the account existed. The account wasn't under the Root, it was in an old OU.
- Multi-line commands pasted from the workbook broke in the terminal. Backslashes ended up mid-line and heredocs got mangled.
- A command without `--profile` fell back to my default profile, which had invalid keys, and returned InvalidClientToken.
- A typo (`--profilemgmt`, no space) gave an "Unknown options" error.

## How I fixed it

- Used `describe-organization` to confirm mgmt was already the management account and carried on with the existing org.
- Renamed existing accounts with `aws account put-account-name` instead of creating new ones, and requested a quota increase to 10.
- Ran `list-parents` to find the account's real parent OU, then used that as the source in `move-account`.
- Wrote multi-line content (functions, AWS config profiles) in the VS Code editor instead of pasting into the terminal.
- Hard-coded account IDs in ~/lab.env and set AWS_PAGER="" so output stops getting stuck.

## Exam takeaway

- AccountNotFoundException on move-account can mean the wrong source parent, not a missing account.
- Organizations, Budgets and Organizations quotas live in us-east-1 even if you work in another region.
- Assuming a role creates temporary credentials. `get-caller-identity` shows `assumed-role/...` instead of `user/...`.
- Always check which profile a command is using. A missing `--profile` silently uses the default.

## Write-it-up answers

**1. Why does AWS recommend running nothing in the management account?**
SCPs don't apply to the management account, so nothing in the organization can restrict it. If it's compromised, the attacker controls every account. Keeping it empty limits the blast radius and keeps it for billing and org admin only.

**2. What happens, step by step, when I type `--profile work`?**
The CLI reads the work profile in ~/.aws/config and sees a role_arn and a source_profile. It uses the mgmt credentials to call STS AssumeRole on OrganizationAccountAccessRole in the workload account. STS returns temporary credentials, and the CLI uses those to run my command inside the workload account.

**3. What did `--feature-set ALL` give me that consolidated billing alone wouldn't?**
Consolidated billing only combines the bills. All features adds central governance: SCPs and other policy types, trusted access for services like GuardDuty, Security Hub and Account Management, and delegated administrators. Account renaming and root email updates from the management account only worked because all features is on.
