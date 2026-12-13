# Lab 06: CloudTrail and alarms

## Goal
One trail that logs every account into the security account's bucket, can't be switched off, and emails me when access-denied errors pile up.

## What I built
- A log archive bucket in the security account, with a policy that only lets my trail write to it
- An organization trail covering every account and region, with log file validation on
- A CloudWatch Logs group, a metric filter that counts access-denied errors, and an alarm that emails me

## Proof
- Five denied calls from the workload account: alarm state [result], email [received / not yet]
- validate-logs: [result]
- stop-logging from the workload account: failed

## What went wrong
- validate-logs on an organization trail needs --account-id, because each account's logs are stored separately.
- Running validate-logs as mgmt failed, because the bucket is in the security account and its policy only allowed CloudTrail. Running it as sec worked.

## Exam takeaway
- An organization trail covers every account, and member accounts can't stop it.
- Log file validation proves logs weren't altered.
- CloudTrail alone doesn't alert anyone. Metric filters and alarms, or EventBridge, do that.