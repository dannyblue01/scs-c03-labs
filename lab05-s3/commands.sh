# Lab 05: S3 data protection

# Bucket name and a KMS key in the workload account
echo "export BUCKET=lab-data-${WORK_ID}" >> ~/lab.env
echo "export WKEY_ID=$(aws kms create-key --profile work --description lab-s3 --query KeyMetadata.KeyId --output text)" >> ~/lab.env
echo "export WKEY_ARN=arn:aws:kms:${REGION}:${WORK_ID}:key/${WKEY_ID}" >> ~/lab.env

# Create the bucket, block public access, turn on versioning
aws s3api create-bucket --profile work --bucket $BUCKET --create-bucket-configuration LocationConstraint=$REGION
aws s3api put-public-access-block --profile work --bucket $BUCKET --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-versioning --profile work --bucket $BUCKET --versioning-configuration Status=Enabled

# Default encryption and the bucket policy
aws s3api put-bucket-encryption --profile work --bucket $BUCKET --server-side-encryption-configuration file://policies/bucket-encryption.json
aws s3api put-bucket-policy --profile work --bucket $BUCKET --policy file://policies/bucket-policy.json

# Tests
aws s3api put-object --profile work --bucket $BUCKET --key ok.txt --body report.txt
aws s3api put-object --profile work --bucket $BUCKET --key bad1.txt --body report.txt --server-side-encryption AES256
aws s3api put-object --profile work --bucket $BUCKET --key bad2.txt --body report.txt --server-side-encryption aws:kms --ssekms-key-id alias/aws/s3
aws s3api list-objects-v2 --profile work --bucket $BUCKET --endpoint-url http://s3.${REGION}.amazonaws.com
aws s3api put-bucket-policy --profile work --bucket $BUCKET --policy file://policies/public-policy-attempt.json

# Macie
aws macie2 enable-macie --profile work
aws macie2 create-classification-job --profile work --job-type ONE_TIME --name lab-scan --s3-job-definition "{\"bucketDefinitions\":[{\"accountId\":\"${WORK_ID}\",\"buckets\":[\"${BUCKET}\"]}]}"

# Cleanup
aws macie2 disable-macie --profile work
aws s3api delete-bucket --profile work --bucket $BUCKET
aws kms schedule-key-deletion --profile work --key-id $WKEY_ID --pending-window-in-days 7