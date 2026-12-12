# Lab 04: KMS

## Goal
Create a KMS key in the security account that the workload account can use, and prove the key policy, not IAM, decides who gets in.

## What I built
- A key (alias/lab-shared) in the security account with yearly rotation on
- A key policy that lets the security account manage the key and the workload account only use it

## Proof
- Encrypt and decrypt from the workload account worked
- Decrypt without the encryption context failed with InvalidCiphertextException
- With the workload statement removed from the key policy, encrypt failed with AccessDenied, even though work has kms:* in IAM
- A grant allowed Decrypt but not Encrypt
- CloudTrail showed the decrypt calls with the encryption context