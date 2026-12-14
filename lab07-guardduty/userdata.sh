#!/bin/bash
for i in $(seq 1 30); do getent hosts guarddutyc2activityb.com; sleep 20; done