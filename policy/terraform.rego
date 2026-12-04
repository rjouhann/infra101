# Policy as code for the Terraform plan (read by conftest).
#
# The same rules run on two inputs (both come from `terraform show -json`):
#   - a PLAN (make policy): resource_changes[], and for each one change.after = what the resource WILL look like.
#   - the LIVE STATE (make audit): values.root_module and its child_modules = what the resource looks like NOW.
#
# deny = a violation: conftest fails (exit code 1), the change must not go ahead.
# warn = a heads-up: conftest prints it but still passes.
package main

import rego.v1

allowed_types := {"t3.micro", "t3.small", "t3.medium"}

# --- Helpers ---------------------------------------------------------------------------------------
# One list of resources, whichever input we got. Each item is {address, type, values}.
# Plan: items being created or updated (deletes have no "after").
resources contains {"address": rc.address, "type": rc.type, "values": rc.change.after} if {
	some rc in input.resource_changes
	rc.change.after != null
}

# State: the resources of the root module and of every child module, however deep.
# The path check keeps walk() on modules only (path = [] or "child_modules", index, "child_modules", ...).
modules contains m if {
	walk(input.values.root_module, [path, m])
	every p in path {
		module_step(p)
	}
}

module_step("child_modules")

module_step(p) if is_number(p)

resources contains {"address": r.address, "type": r.type, "values": r.values} if {
	some m in modules
	some r in m.resources
	r.mode == "managed"
}

# Every resource of a given type.
of_type(type) := [r |
	some r in resources
	r.type == type
]

# Tags of a resource. tags_all includes the provider's default_tags, so we merge both.
tags_of(r) := object.union(object.get(r.values, "tags", {}), object.get(r.values, "tags_all", {}))

# --- Rule 1: only small, cheap instance types ------------------------------------------------------
deny contains msg if {
	some rc in of_type("aws_instance")
	not rc.values.instance_type in allowed_types
	msg := sprintf("%s: instance type %q is not allowed (use t3.micro, t3.small or t3.medium)", [rc.address, rc.values.instance_type])
}

# --- Rule 2: SSH must never be open to the whole internet ------------------------------------------
# An ingress rule "covers" port 22 when from_port <= 22 <= to_port (protocol -1 means all ports).
covers_ssh(ing) if {
	ing.from_port <= 22
	ing.to_port >= 22
}

covers_ssh(ing) if ing.protocol == "-1"

deny contains msg if {
	some rc in of_type("aws_security_group")
	some ing in rc.values.ingress
	covers_ssh(ing)
	"0.0.0.0/0" in ing.cidr_blocks
	msg := sprintf("%s: SSH (port 22) is open to 0.0.0.0/0, restrict it to your own IP", [rc.address])
}

# Same check for the stand-alone rule resource, in case someone uses it instead.
deny contains msg if {
	some rc in of_type("aws_vpc_security_group_ingress_rule")
	covers_ssh({"from_port": rc.values.from_port, "to_port": rc.values.to_port, "protocol": rc.values.ip_protocol})
	rc.values.cidr_ipv4 == "0.0.0.0/0"
	msg := sprintf("%s: SSH (port 22) is open to 0.0.0.0/0, restrict it to your own IP", [rc.address])
}

# --- Rule 3: the disk must be encrypted ------------------------------------------------------------
deny contains msg if {
	some rc in of_type("aws_instance")
	some disk in object.get(rc.values, "root_block_device", [])
	disk.encrypted != true
	msg := sprintf("%s: root disk is not encrypted (set encrypted = true in root_block_device)", [rc.address])
}

# --- Rule 4: every instance carries the project tag ------------------------------------------------
deny contains msg if {
	some rc in of_type("aws_instance")
	not "project" in object.keys(tags_of(rc))
	msg := sprintf("%s: missing the required tag \"project\"", [rc.address])
}

# --- Rule 5 (warning only): t3.medium in prod costs more, make sure it is intended ------------------
warn contains msg if {
	some rc in of_type("aws_instance")
	rc.values.instance_type == "t3.medium"
	tags_of(rc).environment == "prod"
	msg := sprintf("%s: t3.medium in prod is the largest allowed size, check that you need it", [rc.address])
}
