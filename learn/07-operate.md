# 07. Operate: patch, scale, rotate a key (Day 2)

> **You will learn:** the three jobs that start once a server is live: patching without downtime, replacing its SSH key without lockout, and adding a second server. Each has a catch: Terraform and reality can drift apart.
> **Time:** about 25 minutes · **Cost:** about 2 cents per hour (two t3.micro) · **Creates in AWS:** 2 t3.micro instances, one security group, one key pair, two Cloudflare records

Day 0 provisions, Day 1 configures, Day 2 operates: keeping the server running.

## Before you start
- The one-time setup in [00 Start here](00-start-here.md). This step uses `TOOL=ansible` (the default): the other tools handle one server only.
- Step [03 Ansible](03-ansible.md) done once. Reference: [ansible/README.md](../ansible/README.md).

## Steps
1. **Scale to two servers.** `COUNT` is the number of servers. Terraform creates both, and one DNS name points to both.
   ```bash
   make deploy ENV=staging COUNT=2
   ```
   <details><summary>What make runs</summary>

   ```bash
   export TF_VAR_instance_count=2   # the rest as in 01a (apply) and 03 (ansible-playbook): Ansible runs on both servers
   ```
   </details>

   **You should see:** the Ansible recap with two IPs (`ok=8 ... failed=0` each), and `make url ENV=staging` printing `http://staging.demo.rjouhann.net`.
2. **Check that both answer.** The page footer shows the instance id. Ask each server by its own address:
   ```bash
   cd terraform/envs/staging && terraform output public_ips && cd ../../..
   curl -s http://<first-ip>/config.json | grep instance_id
   curl -s http://<second-ip>/config.json | grep instance_id
   ```
   **You should see:** two different `instance_id` values. Through the name, a browser may land on either one: DNS round robin.
3. **Patch.** One server at a time, security updates only, reboot only if needed, then a page check.
   ```bash
   make patch ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   cd ansible
   ansible-playbook -i inventory/staging.ini patch.yml   # one server at a time: security updates, reboot if needed, page check
   # every update, not only security ones: add -e patch_all=true
   ```
   </details>

   **You should see:** a line per server, such as
   `51.20.127.84: already up to date (security only), reboot not needed, page answers (HTTP 200)`
   and a recap with `failed=0`. A new server has nothing to patch. Run it again later and updates will show.
4. **Rotate the SSH key.** Create a new key, add it to every server, prove it works, then remove the old one.
   ```bash
   make rotate-key ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   cd ansible
   ansible-playbook -i inventory/staging.ini rotate-ssh-key.yml -e lab_env=staging   # new key pair on the servers, new .pem file locally
   ```
   </details>

   **You should see:** four plays, the last saying `Done: keys/staging.pem is the new key`, and `failed=0` everywhere.
5. **Check that the new key works and the old one is refused.**
   ```bash
   make ssh ENV=staging          # works: type exit to leave
   make configure ENV=staging    # works: Ansible uses the new key
   ```
   **You should see:** a shell on the first server, then `ok=8 ... changed=0 ... failed=0` for each server. The playbook already tried the old key and was refused (`Permission denied (publickey...)`).

## Break it on purpose
1. **Force a reboot.** On the first server, simulate an update that needs one, then patch:
   ```bash
   make ssh ENV=staging
   sudo dnf reinstall -y glibc       # then: exit
   make patch ENV=staging
   ```
   `needs-restarting -r` now says a reboot is needed. **You should see:** `reboot done` for that server only, while the other stays up.

   This would happen even without `serial: 1`: only one server needs a reboot here. Without it, Ansible runs each
   task on all servers at the same time (up to 5 by default). `serial: 1` matters in two other cases:
   - **Every server needs a reboot**, for example after a new kernel. Without `serial`, they all reboot together and
     the site is down for a minute or two. With `serial: 1`, server 1 patches, reboots and passes the page check
     before server 2 starts, so one server always answers.
   - **An update is bad.** Without `serial`, it breaks every server at once. With `serial: 1`, it breaks server 1,
     that batch fails, and Ansible stops before it touches server 2.
2. **Meet the catch of key rotation.** Rotation changed the servers, not Terraform.
   ```bash
   make plan ENV=staging COUNT=2
   ```
   **You should see:** `local_sensitive_file.private_key[0] will be created`. Terraform still holds the old key in its state and would write it back to `keys/staging.pem` on the next `make up`. So the playbook keeps a copy as `keys/staging-rotated.pem`. After such an `up`, restore it with `cp terraform/keys/staging-rotated.pem terraform/keys/staging.pem`. How teams avoid this: see "One owner per key" under [In real life](#in-real-life).
3. **Forget COUNT.** Run `make plan ENV=staging` (no `COUNT`). Terraform wants to destroy the second server, because the code now says one. `COUNT` is part of the description: give it to `plan` and `up` every time.

## What just happened
- **Scaling** is a number in the code. `instance_count` became `count`, so Terraform has `module.web.aws_instance.web[0]` and `[1]`. Changing `COUNT` adds or removes servers; the others stay.
- **DNS round robin**: one A record per server, all with the same name. A resolver returns every address and a browser picks one. It is simple, but nothing checks that a server is healthy.
- **Patching** is idempotent: install the updates, reboot only when `needs-restarting -r` says so. `serial: 1` patches one server at a time, so the others keep answering and a bad update stops at the first server.
- **Key rotation** is ordered so you cannot lock yourself out: add the new key, prove it logs in, then remove the old one. If any server fails the test, none loses its old key.
- **Drift**: after rotation the servers have the new key, but Terraform believes the old one (in its state and the AWS key pair). The same happens whenever someone changes a managed thing by hand or with another tool.
- **`make down` does not need `COUNT`.** Destroy removes everything in the state, so a forgotten `COUNT` cannot leave a server running.
- Files: `ansible/patch.yml`, `ansible/rotate-ssh-key.yml`, and `instance_count` in `terraform/modules/web/variables.tf`.

## In real life
- **Load balancers and Auto Scaling groups** replace DNS round robin. A load balancer checks health and sends traffic only to healthy servers. A scaling group adds, removes and replaces servers by itself.
- Teams often **patch by replacing**: bake a new image (step [05](05-packer.md)), roll out new servers behind the load balancer, remove the old. Patching in place, as here, is common for long-lived servers.
- **One owner per key.** The catch in "Break it on purpose" comes from two tools owning the same key: Terraform
  made it, Ansible replaced it. Do not fix that by editing the state to match. Give each tool one job instead:
  - **The key lives outside Terraform** (the usual choice). Make it with `ssh-keygen` or a secrets manager such as
    AWS Secrets Manager, and give Terraform only the public key (this module already takes `ssh_public_key`). To rotate: make a
    new key, update the variable, and let Ansible put it on the running servers. The private key never enters
    the state, where it is a secret stored in S3.
  - **Terraform owns the key, Ansible distributes it.** `terraform apply -replace=module.web.tls_private_key.ssh`
    makes the new key and key pair. AWS uses a key pair only at first boot, so Ansible then adds the new key to
    the running servers and removes the old one. State and servers agree again.
- **Often there is no SSH key at all.** Teams use AWS Systems Manager Session Manager or EC2 Instance Connect
  (short-lived access tied to a person), or SSH certificates from a certificate authority that expire on their own. Then there is
  nothing to rotate.
- Words to know: **rolling update** (one at a time, like `serial: 1`), **maintenance window**, **drift**, **break-glass access** (an emergency key kept sealed).
- Patching and key changes usually sit inside a **change process**: ticket, approval, window and rollback plan, even when the playbook is this short.

## Clean up
```bash
make down ENV=staging
rm -f terraform/keys/staging-rotated.pem   # the copy kept by the rotation
```
**You should see:** `Destroy complete!` (no `COUNT` needed: both servers go).

## Check yourself
1. Why does key rotation remove the old key last?
2. You run `make up ENV=staging` without `COUNT=2` while two servers exist. What happens, and why?
3. What does a load balancer do that DNS round robin does not?

<details>
<summary>Answers</summary>

1. So you always have a working key. If adding or testing the new key fails, the old one is still in place.
2. Terraform plans to destroy the second server, because `instance_count` is back to 1 in the code. Terraform makes reality match the code, and the count is part of it.
3. It checks that each server is healthy and stops sending traffic to a broken one. Round robin keeps returning every address, dead ones included, until the DNS record changes.
</details>

Next: [08 Drift and policy](08-drift-policy.md).
