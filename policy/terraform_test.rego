# Unit tests for terraform.rego. Run with: opa test policy/ -v
# Each test feeds a tiny fake plan to the rules (no AWS, no Terraform needed).
package main

import rego.v1

# A good instance; tests override one field at a time.
good_instance := {
	"instance_type": "t3.micro",
	"root_block_device": [{"encrypted": true}],
	"tags": {"Name": "x"},
	"tags_all": {"project": "terraform-ansible-demo", "environment": "staging"},
}

plan_with(type, addr, after) := {"resource_changes": [{"address": addr, "type": type, "change": {"after": after}}]}

sg(cidrs, from_port, to_port) := plan_with("aws_security_group", "aws_security_group.web", {"ingress": [{"from_port": from_port, "to_port": to_port, "protocol": "tcp", "cidr_blocks": cidrs}]})

# --- instance type ---
test_type_ok if count(deny) == 0 with input as plan_with("aws_instance", "aws_instance.web[0]", good_instance)

test_type_bad if {
	r := deny with input as plan_with("aws_instance", "aws_instance.web[0]", object.union(good_instance, {"instance_type": "t3.large"}))
	count(r) == 1
	some m in r
	contains(m, "aws_instance.web[0]")
}

# --- several instances (instance_count = 2): every one is checked, each message names its own address ---
two := {"resource_changes": [
	{"address": "aws_instance.web[0]", "type": "aws_instance", "change": {"after": good_instance}},
	{"address": "aws_instance.web[1]", "type": "aws_instance", "change": {"after": object.union(good_instance, {"instance_type": "t3.large"})}},
]}

test_second_instance_checked if {
	r := deny with input as two
	count(r) == 1
	some m in r
	contains(m, "aws_instance.web[1]")
}

# --- SSH ---
test_ssh_restricted_ok if count(deny) == 0 with input as sg(["203.0.113.4/32"], 22, 22)

test_ssh_open_bad if {
	r := deny with input as sg(["0.0.0.0/0"], 22, 22)
	count(r) == 1
}

test_http_open_ok if count(deny) == 0 with input as sg(["0.0.0.0/0"], 80, 80)

test_port_range_covering_ssh_bad if count(deny) == 1 with input as sg(["0.0.0.0/0"], 0, 1024)

# --- encryption ---
test_encrypted_ok if count(deny) == 0 with input as plan_with("aws_instance", "aws_instance.web[0]", good_instance)

test_unencrypted_bad if {
	r := deny with input as plan_with("aws_instance", "aws_instance.web[0]", object.union(good_instance, {"root_block_device": [{"encrypted": false}]}))
	count(r) == 1
}

# --- project tag ---
test_tag_in_tags_ok if count(deny) == 0 with input as plan_with("aws_instance", "aws_instance.web[0]", object.union(object.remove(good_instance, ["tags_all"]), {"tags": {"project": "p"}}))

test_tag_missing_bad if {
	# object.union merges nested objects, so remove the tags instead of overriding them.
	untagged := object.remove(good_instance, ["tags", "tags_all"])
	r := deny with input as plan_with("aws_instance", "aws_instance.web[0]", untagged)
	count(r) == 1
}

# --- prod + t3.medium warning ---
test_warn_prod_medium if {
	after := object.union(good_instance, {"instance_type": "t3.medium", "tags_all": {"project": "p", "environment": "prod"}})
	count(warn) == 1 with input as plan_with("aws_instance", "aws_instance.web[0]", after)
}

test_no_warn_staging_medium if {
	after := object.union(good_instance, {"instance_type": "t3.medium"})
	count(warn) == 0 with input as plan_with("aws_instance", "aws_instance.web[0]", after)
}

test_no_warn_prod_micro if {
	after := object.union(good_instance, {"tags_all": {"project": "p", "environment": "prod"}})
	count(warn) == 0 with input as plan_with("aws_instance", "aws_instance.web[0]", after)
}

# Deleted resources (after = null) are ignored.
test_delete_ignored if count(deny) == 0 with input as plan_with("aws_instance", "aws_instance.web[0]", null)
