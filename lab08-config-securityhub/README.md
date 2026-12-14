# Lab 08: Config and Security Hub

## Goal
Catch SSH open to the internet and fix it automatically, then see findings from every account in one place.

## What I built
- A Config recorder for security groups and S3 buckets, delivering to its own bucket
- The INCOMING_SSH_DISABLED rule (lab-restricted-ssh) with automatic remediation through SSM
- A lab-remediate role that can only remove security group rules
- Security Hub run from the security account, with the workload account as a member

## Proof
- Opened port 22 to 0.0.0.0/0 on lab-open-ssh. Config marked it NONCOMPLIANT, which triggered the automatic fix
- Remediation status: SUCCEEDED on the bad security group
- Inbound rules after the fix: [] (the open SSH rule was removed with no human involved)
- GuardDuty findings visible in Security Hub: UnauthorizedAccess:EC2/SSHBruteForce from the security account, severity LOW, shown in ASFF format as TTPs/Initial Access

## What went wrong
- The policies folder didn't exist, so put-bucket-policy couldn't find the file.
- lab-open-ssh already existed from an earlier try, so I looked up its ID instead of creating it.
- The Lab 2 SCP blocked turning off Config and Security Hub during cleanup, so I detached it, cleaned up, then re-attached it.