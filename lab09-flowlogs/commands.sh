# Lab 09: Flow Logs and Athena

# Names
echo "export FLOW_BUCKET=lab-flow-${WORK_ID}" >> ~/lab.env

# Bucket and flow logs for the whole VPC
aws s3api create-bucket --profile work --bucket $FLOW_BUCKET --create-bucket-configuration LocationConstraint=$REGION
aws ec2 create-flow-logs --profile work --resource-type VPC --resource-ids $VPC_ID --traffic-type ALL --log-destination-type s3 --log-destination arn:aws:s3:::${FLOW_BUCKET} --max-aggregation-interval 60

# Public honeypot instance
AMI=$(aws ssm get-parameter --profile work --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text)
aws ec2 run-instances --profile work --image-id $AMI --instance-type t3.micro --associate-public-ip-address --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=lab-honeypot}]'

# Athena helper (lives in ~/lab.env)
q() {
  local id state
  id=$(aws athena start-query-execution --profile work --query-string "$1" --query-execution-context Database=lab --result-configuration OutputLocation=s3://${FLOW_BUCKET}/athena-results/ --query QueryExecutionId --output text)
  while true; do
    state=$(aws athena get-query-execution --profile work --query-execution-id $id --query QueryExecution.Status.State --output text)
    case $state in SUCCEEDED|FAILED|CANCELLED) break;; esac
    sleep 2
  done
  echo "[$state]"
  [ "$state" = FAILED ] && aws athena get-query-execution --profile work --query-execution-id $id --query QueryExecution.Status.StateChangeReason --output text
  aws athena get-query-results --profile work --query-execution-id $id --query 'ResultSet.Rows[].Data[].VarCharValue' --output text
}

# Database and table
aws athena start-query-execution --profile work --query-string "CREATE DATABASE IF NOT EXISTS lab" --result-configuration OutputLocation=s3://${FLOW_BUCKET}/athena-results/
q "CREATE EXTERNAL TABLE IF NOT EXISTS lab_flow (version int, account_id string, interface_id string, srcaddr string, dstaddr string, srcport int, dstport int, protocol bigint, packets bigint, bytes bigint, start bigint, \`end\` bigint, action string, log_status string) ROW FORMAT DELIMITED FIELDS TERMINATED BY ' ' LOCATION 's3://${FLOW_BUCKET}/AWSLogs/${WORK_ID}/vpcflowlogs/${REGION}/' TBLPROPERTIES ('skip.header.line.count'='1')"

# Investigation
q "SELECT action, count(*) AS flows FROM lab_flow GROUP BY action"
q "SELECT dstport, count(*) AS hits FROM lab_flow WHERE action='REJECT' GROUP BY dstport ORDER BY hits DESC LIMIT 10"
q "SELECT srcaddr, count(DISTINCT dstport) AS ports_tried, count(*) AS hits FROM lab_flow WHERE action='REJECT' GROUP BY srcaddr ORDER BY ports_tried DESC LIMIT 10"
q "SELECT dstaddr, sum(bytes) AS total_bytes FROM lab_flow WHERE action='ACCEPT' GROUP BY dstaddr ORDER BY total_bytes DESC LIMIT 10"
q "SELECT from_unixtime(start) AS time, dstport, action, packets FROM lab_flow WHERE srcaddr='80.82.65.141' ORDER BY start LIMIT 30"

# Cleanup
aws ec2 terminate-instances --profile work --instance-ids $IID2
FL=$(aws ec2 describe-flow-logs --profile work --filter Name=resource-id,Values=$VPC_ID --query 'FlowLogs[].FlowLogId' --output text)
aws ec2 delete-flow-logs --profile work --flow-log-ids $FL
q "DROP TABLE IF EXISTS lab_flow"
q "DROP DATABASE IF EXISTS lab"
aws s3 rm s3://$FLOW_BUCKET --recursive --profile work
aws s3api delete-bucket --profile work --bucket $FLOW_BUCKET