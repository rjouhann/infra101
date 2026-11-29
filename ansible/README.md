# Ansible

Ansible runs tasks, described in YAML, on your servers over SSH. Created in 2012 and now owned by Red Hat, it is one of the most used configuration tools.

## Push, agentless

Ansible **pushes**: you run it from your laptop (or a controller), it connects over SSH, does the work and leaves. Nothing is installed on the server (**agentless**). Puppet and Chef usually keep a pulling agent on every server.

## The pieces

- **Inventory**: the machines, in groups. Terraform writes `inventory/<env>.ini` with the instance IP in `[web]`, plus variables such as `demo_env` and `demo_accent`.
- **Playbook**: which hosts get which tasks. Ours is `site.yml`.
- **Role**: a folder of tasks, templates and files for one job. Ours is `roles/webserver`.
- **Modules**: what a task calls: `dnf`, `copy`, `template`, `service`, `uri`.
- **Template**: a Jinja2 file (`config.json.j2`) filled with inventory variables.

## Idempotence

Modules check the current state and act only when it differs. A first run reports `changed` tasks. A second run reports `changed=0` in the `PLAY RECAP`. Running a playbook twice is safe.

## Check mode

`--check --diff` shows what a run would change, with a diff of file contents, and changes nothing:

```bash
cd ansible && ansible-playbook -i inventory/staging.ini site.yml --check --diff
```

## How this lab uses it

`make deploy` runs Terraform, then `ansible-playbook -i inventory/<env>.ini site.yml`. The playbook waits for SSH, installs nginx, copies `app/index.html`, writes `config.json` from the template, starts nginx and checks that the page answers. `ansible.cfg` accepts a new host key the first time and refuses a changed one. `make configure ENV=staging` runs it again on an existing instance.

## Where it is used

Teams configure fleets, patch servers, deploy apps and glue systems together. Large organizations run it from a central controller with a UI, access control and schedules: Red Hat Ansible Automation Platform, or its open-source upstream AWX.

Walkthroughs: [learn/03-ansible.md](../learn/03-ansible.md), [learn/07-operate.md](../learn/07-operate.md).
