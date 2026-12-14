import boto3, os

ec2 = boto3.client("ec2")

def handler(event, context):
    finding = event["detail"]
    iid = finding["resource"]["instanceDetails"]["instanceId"]

    # 1. Isolate: replace all its security groups with the empty quarantine group
    ec2.modify_instance_attribute(InstanceId=iid, Groups=[os.environ["QUARANTINE_SG"]])

    # 2. Label it, so people know why it was isolated
    ec2.create_tags(Resources=[iid], Tags=[{"Key": "lab-quarantined", "Value": finding["type"][:250]}])

    # 3. Preserve evidence: snapshot every disk attached to it
    inst = ec2.describe_instances(InstanceIds=[iid])["Reservations"][0]["Instances"][0]
    for mapping in inst["BlockDeviceMappings"]:
        ec2.create_snapshot(VolumeId=mapping["Ebs"]["VolumeId"], Description=f"forensic {iid} {finding['id']}")

    print(f"Quarantined {iid} for {finding['type']}")
    return {"quarantined": iid}