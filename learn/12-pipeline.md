# 12. Pipeline: Packer, Terraform, Ansible

> **You will learn:** how three tools chain together. Packer bakes the image, Terraform launches it, Ansible handles what changes later (day 2).
> **Time:** about 20 minutes · **Cost:** about 1 cent per hour (t3.micro) plus a few cents a month for the AMI snapshot, if you keep it · **Creates in AWS:** one AMI and its snapshot, one t3.micro instance, a security group, a key pair, and a Cloudflare record

## Before you start
- The one-time setup in [00 Start here](00-start-here.md), `brew install packer ansible`.
- Step [04 Packer](04-packer.md) is useful background. Reference: [packer/README.md](../packer/README.md).

## Steps
1. **Bake the image (Packer).** It starts a temporary server, installs nginx and the page, saves an AMI, then deletes the temporary server.
   ```bash
   make image
   ```
   **You should see:** about 4 minutes later, `Build 'amazon-ebs.web' finished after 4 minutes 2 seconds.` and `eu-north-1: ami-...`.
2. **Launch it (Terraform).** `TOOL=packer` makes Terraform pick the newest AMI tagged `role=web-image`.
   ```bash
   make deploy ENV=staging TOOL=packer
   ```
   **You should see:** `Apply complete!`, then `nothing to configure: the image is baked`.
3. **Check the page.** nginx was already in the image. Only `config.json` was written at first boot.
   ```bash
   curl http://staging.demo.rjouhann.net/config.json
   ```
   **You should see:** `"tool": "packer"` and `"env": "staging"`.
4. **Look at the inventory.** Terraform writes it for every tool, even `packer`, so Ansible can reach this server.
   ```bash
   cat ansible/inventory/staging.ini
   ```
   **You should see:** a `[web]` group with the instance IP and `demo_tool=packer`.
5. **Day 2 with Ansible.** Apply the patch playbook on top of the baked server.
   ```bash
   make patch ENV=staging
   ```
   **You should see:** `already up to date (security only), reboot not needed, page answers (HTTP 200)` and `failed=0`.
6. **Run the full playbook.** It shows what the image already did.
   ```bash
   cd ansible && ansible-playbook -i inventory/staging.ini site.yml
   ```
   **You should see:** `changed=1`. Only `Publish config.json` changed. Installing nginx and publishing the page were already `ok`.

## Break it on purpose
1. Change the page in `app/index.html`, then run `make deploy ENV=staging TOOL=packer` again. The server does not change: Terraform sees the same AMI. You need `make image` first, then a replacement of the instance.
2. Edit the server by hand: `make ssh ENV=staging`, then `echo '{}' | sudo tee /usr/share/nginx/html/config.json`. Reload `/config.json`: it is empty. Run the playbook from step 6: `config.json` is back. A baked server has no agent, so only a tool you run (or a replacement) fixes it.

## What just happened
- Each tool did one job. **Packer** built the image once. **Terraform** created servers from it. **Ansible** touched a running server.
- Because the image already held nginx and the page, step 6 changed almost nothing. Ansible only had `config.json` left to write.
- The inventory file is the link between Terraform and Ansible. Terraform knows the IPs, Ansible reads them.
- Day-2 changes like patches fit Ansible well. For anything that belongs in every server, bake a new image instead.

## In real life
- A **pipeline** (CI) runs the three stages on a merge: build the image, plan and apply, then run smoke tests.
- Teams often keep two paths: **immutable** (new image, replace the servers) for most changes, and a config tool for urgent patches. A good team then bakes the patch into the next image.
- Images are **versioned** and promoted: staging first, then prod with the same AMI. Old ones are cleaned up on a schedule.
- Tools like **Image Builder** or **Packer in CI** replace `make image`. Ansible can also be the provisioner inside Packer.
- Words to know: **golden image**, **immutable infrastructure**, **day 2**, **drift**, **promotion**.

## Clean up
```bash
make down ENV=staging TOOL=packer
make image-clean YES=1
```
**You should see:** `Destroy complete! Resources: 9 destroyed.`, then `Deregistered ami-...` and `Deleted snap-...`.

## Check yourself
1. What does Terraform use to find the image?
2. Why did step 6 change only one thing?
3. When would you bake a new image instead of running Ansible?

<details><summary>Answers</summary>

1. The newest AMI tagged `role=web-image`.
2. nginx and the page were already in the image. Only `config.json` is written per server.
3. When the change belongs on every server, so new servers start with it too.
</details>

Next: step 13, [Puppet agent on a schedule](13-puppet-agent.md).
