# Ansible

Ansible is a configuration tool: you describe tasks in YAML and Ansible runs them on your servers over SSH. It was
created in 2012, is now owned by Red Hat, and is one of the most used tools for configuring servers.

## Push, agentless

Ansible **pushes**: you run it from your laptop (or a controller), it connects over SSH, does the work and leaves.
Nothing is installed on the server, which is why it is called **agentless**. Puppet and Chef usually keep an agent
on every server that pulls its configuration.

## The pieces

- **Inventory**: the list of machines, in groups. Terraform writes `inventory/<env>.ini` with the instance IP in the
  `[web]` group, plus variables such as `demo_env` and `demo_accent`.
- **Playbook**: a YAML file that says which hosts get which tasks. Ours is `site.yml`.
- **Role**: a folder that groups tasks, templates and files for one job. Ours is `roles/webserver`.
- **Modules**: the building blocks a task calls: `dnf` (install a package), `copy`, `template`, `service`, `uri`.
- **Template**: a Jinja2 file (`config.json.j2`) filled with inventory variables.

## Idempotence

Modules check the current state first and only act when it differs. A first run reports `changed` tasks, a second
run reports `changed=0` in the `PLAY RECAP`. Running a playbook twice is safe.

## Check mode

`--check --diff` shows what a run would change, with a diff of file contents, and changes nothing:

```bash
cd ansible && ansible-playbook -i inventory/staging.ini site.yml --check --diff
```

## How this lab uses it

`make deploy` runs Terraform, then `ansible-playbook -i inventory/<env>.ini site.yml`. The playbook waits for SSH,
installs nginx, copies `app/index.html`, writes `config.json` from the template, starts nginx and checks that the
page answers. `ansible.cfg` accepts a new host key the first time and refuses a changed one.
`make configure ENV=staging` runs it again on an existing instance.

## Where it is used today

Teams run Ansible to configure fleets, patch servers, deploy applications and glue systems together. Large
organizations usually run it from a central controller with a UI, access control and schedules: Red Hat Ansible
Automation Platform, or its open-source upstream AWX.

Walkthrough: [learn/01-ansible.md](../learn/01-ansible.md).
