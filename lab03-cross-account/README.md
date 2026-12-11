# Lab 03: Cross-account roles

## Goal
Give the security account read-only audit access to the workload account, protected by an external ID and with a record of who used it.

## What I built
- A lab-auditor role in the workload account with SecurityAudit (read-only) attached
- A trust policy that lets the security account assume it only with the external ID, and lets it set a source identity

## Proof
- Assuming the role without the external ID: AccessDenied
- With the external ID and source identity: worked, and get-caller-identity showed assumed-role/lab-auditor/daniel-audit
- list-roles worked, but s3 mb failed with AccessDenied
- CloudTrail showed sessionName daniel-audit and sourceIdentity daniel
- Access Analyzer finding when an outside account was added: [result]

## What went wrong
- AssumeRole failed on sts:SetSourceIdentity. I fixed it by giving SetSourceIdentity its own statement in the trust policy.
- IAM rejected the workbook's example account 111122223333 because it doesn't exist. I used a real AWS-owned account (985666609251) instead.
- zsh treats [ ] as a file pattern, so --query values with brackets need single quotes.

## Exam takeaway
- An external ID stops the confused deputy problem.
- A source identity shows which person used a shared role, and CloudTrail records it.
- Assumed-role credentials are temporary and only have the role's permissions.
