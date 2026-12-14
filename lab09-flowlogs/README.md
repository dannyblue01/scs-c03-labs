# Lab 09: Flow Logs and Athena

## Goal
Capture every network flow in the workload VPC and investigate real internet scans with SQL.

## What I built
- VPC Flow Logs for the whole workload VPC, sent to S3 every minute
- A public instance (lab-honeypot) using the default security group, which blocks all inbound traffic
- An Athena table over the log files, plus a small q helper to run queries from the terminal

## Proof
Within about 25 minutes of launching the honeypot:
- 210 rejected flows and 116 accepted flows
- Top probed ports: 8888 (6 hits), 8081 (3), then 8090, 8069, 17001, 443, 34567 and 80 (2 each). These are mostly web, admin panel and IoT device ports.
- Noisiest source:  tried 15 different ports, one hit each, which is a classic port scan. Others: 138.226.239.93 and 77.91.71.83 (11 ports each), 45.141.233.149 (10).
- Largest accepted traffic: 172.31.12.117 (18,456 bytes) and 15.156.212.41 (10,472 bytes). Both are small and normal, private VPC traffic and an AWS address, with nothing that looks like data theft.
- Timeline for 80.82.65.141: at least 30 attempts between 06:02 and 06:29 UTC, each on a different random high port (13125 to 25019), one packet each, all rejected. That's a slow, spread-out port scan.

## What went wrong
- The q helper was a multi-line function, so I added it to lab.env in the editor instead of pasting it into the terminal.
- The CREATE TABLE query lost spaces when pasted, running ")" into "ROW" and "' '" into "LOCATION". I added them back.
- I first ran the timeline query with the workbook's placeholder IP, which returned nothing.