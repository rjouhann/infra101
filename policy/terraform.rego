# Policy as code for the Terraform plan (read by conftest).
#
# Input: the JSON from `terraform show -json <planfile>`. We look at resource_changes[],
# and for each one at change.after = what the resource WILL look like once applied.
#
# deny = a violation: conftest fails (exit code 1), the change must not go ahead.
# warn = a heads-up: conftest prints it but still passes.
package main

import rego.v1

allowed_types := {"t3.micro", "t3.small", "t3.medium"}

# --- Helpers ---------------------------------------------------------------------------------------
# Every resource of a given type that is being created or updated (deletes have no "after").
resources(type) := [rc |
	some rc in input.resource_changes
	rc.type == type
	rc.change.after != null
]

# Tags of a resource. tags_all includes the provider's default_tags, so we merge both.
tags_of(rc) := object.union(object.get(rc.change.after, "tags", {}), object.get(rc.change.after, "tags_all", {}))

# --- Rule 1: only small, cheap instance types ------------------------------------------------------
deny contains msg if {
	some rc in resources("aws_instance")
	not rc.change.after.instance_type in allowed_types
	msg := sprintf("%s: instance type %q is not allowed (use t3.micro, t3.small or t3.medium)", [rc.address, rc.change.after.instance_type])
}

# --- Rule 2: SSH must never be open to the whole internet ------------------------------------------
# An ingress rule "covers" port 22 when from_port <= 22 <= to_port (protocol -1 means all ports).
covers_ssh(ing) if {
	ing.from_port <= 22
	ing.to_port >= 22
}

covers_ssh(ing) if ing.protocol == "-1"

deny contains msg if {
	some rc in resources("aws_security_group")
	some ing in rc.change.after.ingress
	covers_ssh(ing)
	"0.0.0.0/0" in ing.cidr_blocks
	msg := sprintf("%s: SSH (port 22) is open to 0.0.0.0/0, restrict it to your own IP", [rc.address])
}

# Same check for the stand-alone rule resource, in case someone uses it instead.
deny contains msg if {
	some rc in resources("aws_vpc_security_group_ingress_rule")
	covers_ssh({"from_port": rc.change.after.from_port, "to_port": rc.change.after.to_port, "protocol": rc.change.after.ip_protocol})
	rc.change.after.cidr_ipv4 == "0.0.0.0/0"
	msg := sprintf("%s: SSH (port 22) is open to 0.0.0.0/0, restrict it to your own IP", [rc.address])
}

# --- Rule 3: the disk must be encrypted ------------------------------------------------------------
deny contains msg if {
	some rc in resources("aws_instance")
	some disk in object.get(rc.change.after, "root_block_device", [])
	disk.encrypted != true
	msg := sprintf("%s: root disk is not encrypted (set encrypted = true in root_block_device)", [rc.address])
}

# --- Rule 4: every instance carries the project tag ------------------------------------------------
deny contains msg if {
	some rc in resources("aws_instance")
	not "project" in object.keys(tags_of(rc))
	msg := sprintf("%s: missing the required tag \"project\"", [rc.address])
}

# --- Rule 5 (warning only): t3.medium in prod costs more, make sure it is intended ------------------
warn contains msg if {
	some rc in resources("aws_instance")
	rc.change.after.instance_type == "t3.medium"
	tags_of(rc).environment == "prod"
	msg := sprintf("%s: t3.medium in prod is the largest allowed size, check that you need it", [rc.address])
}
