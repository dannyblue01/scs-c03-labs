# Lab 02: SCP guardrails

## Goal
Stop anyone in the workload OU, admins included, from switching off security tools or using regions other than ca-central-1 and us-east-1.

## What I built
An SCP called lab-guardrails with two denies, attached to the lab-workloads OU:
- ProtectSecurityTooling: blocks stopping or deleting CloudTrail, GuardDuty, Security Hub and Config (except a lab-break-glass role)
- ApprovedRegionsOnly: blocks other regions, with global services like IAM and STS exempt

## Proof
| Test | Expected | Result |
|---|---|---|
| work, ca-central-1 | works | |
| work, us-west-2 | denied by SCP | |
| work, stop-logging | AccessDenied | |
| mgmt, us-west-2 | works | |
| sec, us-west-2 | works | |

## What went wrong
- SCPs were already enabled, so enable-policy-type returned PolicyTypeAlreadyEnabledException. Fine.
- $SCP_ID came back empty, so attach-policy failed. Two commands had been glued together when I pasted.

## Exam takeaway
SCPs only limit, never grant. They apply to everyone in an account, admins too, but never to the management account.

## Write-it-up answers
1. Why could an admin in the workload account not run describe-vpcs in us-west-2?
2. Why did the management account get through? What does that mean for where you run workloads?
3. Why does the region statement need NotAction for IAM and STS?