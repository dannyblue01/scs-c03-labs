# Lab 07: GuardDuty auto-response

## Goal
When GuardDuty spots a compromised EC2 instance, automatically isolate it, tag it and snapshot its disk, with no human involved.

## What I built
- GuardDuty run from the security account as delegated admin, auto-enabled for every account
- A lab-quarantine security group with no inbound or outbound rules
- A Lambda (lab-isolate) that swaps the instance into quarantine, tags it and snapshots its disks
- An EventBridge rule that calls the Lambda for EC2 findings of severity 4 or higher
- A test instance (lab-victim) that looks up a GuardDuty test domain to trigger a real finding

## Proof
- GuardDuty finding on lab-victim: [result]
- Instance moved to lab-quarantine only, with a lab-quarantined tag: yes, tagged Backdoor:EC2/C&CActivity.B!DNS
- Forensic snapshot created: snap-0d5ac72039bfd653b, completed, "forensic i-05ace982cf8e7c22b ..."
- Lambda log: "Quarantined i-05ace982cf8e7c22b for Backdoor:EC2/C&CActivity.B!DNS", run in about 1.3 seconds

## What went wrong
- zsh broke on the ! in a finding type inside double quotes. Single quotes fixed it.
- zsh doesn't split $IDS into separate values. ${=IDS} fixed it.
- $QSG came back empty because the security group already existed, so I looked up its ID and added it to lab.env by hand.
- GuardDuty didn't show in the console until I switched to the security account and the ca-central-1 region.