# 05. Packer: bake the server once, boot it many times

Day 1: configure, but moved into the image: the work is done before Day 0 creates any server.

> **You will learn:** mutable vs immutable servers, and how Packer, Terraform and Ansible chain.
> **Time:** about 20 minutes · **Cost:** about 1 cent per hour, plus a few cents a month for the image · **Creates in AWS:** a temporary builder (deleted), 1 AMI and its snapshot, 1 EC2 instance, a key pair, a DNS record

## Before you start
- `brew install packer`, and the one-time setup in [00 Start here](00-start-here.md).
- Reference: [packer/README.md](../packer/README.md).

## Steps
1. **Bake the image.** Packer starts a temporary machine, installs nginx and the page, saves an AMI, deletes the machine.
   ```bash
   make image
   ```
   <details><summary>What make runs</summary>

   ```bash
   cd packer
   packer init web.pkr.hcl
   packer build -var region=$AWS_REGION web.pkr.hcl   # builds the AMI in your Region
   ```
   </details>

   **You should see:** about 4 minutes of `==> amazon-ebs.web: ...`, then `Build 'amazon-ebs.web' finished after 4 minutes 2 seconds.` and `<your Region>: ami-...`.

   **Why it is slow (4 to 8 minutes is normal).** Most of it is waiting, not your code:

   | Phase | About | In the output |
   |---|---|---|
   | Start a temporary t3.micro | 30 to 60 s | `Launching a source AWS instance...` |
   | Wait for SSH | 30 to 60 s | `Waiting for SSH to become available...` |
   | Install nginx and copy the page | 1 to 2 min | `Provisioning with shell script...` |
   | Stop the instance (clean disk copy) | about 30 s | `Stopping the source instance...` |
   | Snapshot the disk and register the AMI | 2 to 4 min | `Waiting for AMI to become ready...` (the long, quiet part) |
   | Delete the instance, key and security group | about 30 s | `Terminating the source AWS instance...` |

   That is the trade-off of this step: the slow part happens once, in a build, and every server then starts from the
   finished image in seconds. Teams run `packer build` in CI, not at deploy time.
2. **Deploy from it (Day 0).** Terraform picks the newest AMI tagged `role=web-image`.
   ```bash
   make deploy ENV=staging TOOL=packer
   ```
   <details><summary>What make runs</summary>

   ```bash
   export TF_VAR_config_tool=packer   # Terraform finds the newest AMI tagged role=web-image
   # then terraform apply as in 01a; nothing to configure, the image is baked
   ```
   </details>

   **You should see:** `Apply complete!`, then `nothing to configure: the image is baked`.
3. **Check the page.** nginx was there at first boot. Only `config.json` is written then, by `user_data`, because it differs per instance.
   ```bash
   curl http://<staging IP or name>/config.json
   ```
   **You should see:** `"tool": "packer"` and `"env": "staging"`.
4. **Day 2 with Ansible on top.** Terraform writes the inventory for every tool, so Ansible can reach this server.
   ```bash
   make patch ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   cd ansible
   ansible-playbook -i inventory/staging.ini patch.yml   # dnf updates on every server of staging
   ```
   </details>

   **You should see:** `already up to date (security only), reboot not needed, page answers (HTTP 200)` and `failed=0`.
5. **Run the full playbook.** It shows what the image already did.
   ```bash
   cd ansible && ansible-playbook -i inventory/staging.ini site.yml; cd ..
   ```
   **You should see:** `changed=1`: only `Publish config.json`. nginx and the page were already `ok`.

## Break it on purpose
1. Change the page by hand, then `exit`.
   ```bash
   make ssh ENV=staging TOOL=packer
   echo "I was here" | sudo tee /usr/share/nginx/html/index.html
   ```
   Reload: the page is replaced, and no agent repairs it.
2. Do what immutable teams do: replace the server.
   ```bash
   make down ENV=staging TOOL=packer
   make deploy ENV=staging TOOL=packer
   ```
   **You should see:** the original page, from a fresh machine.
3. Edit `app/index.html` and run `make deploy` again: nothing changes. The AMI is the same. Run `make image` first, then replace the instance.

## What just happened
- Before, the machine booted empty and a tool configured it (**mutable**: changed in place, drifts over time). Packer did that work first. The result is a **golden image**, and servers are **immutable**: bake a new image and replace, never fix.
- Boot is fast and cannot fail halfway through an install. The price: every change needs a new image.
- Each tool had one job: Packer built the image, Terraform launched it, Ansible touched a running server. The inventory file links Terraform and Ansible.
- Patches fit Ansible. Anything every server needs belongs in the next image.

## In real life
- A CI pipeline bakes on every change, then plans and applies, then runs smoke tests. Images are versioned and promoted: staging first, then prod with the same AMI.
- Packer often runs Ansible inside the bake. Old images are deleted on a schedule.
- Words to know: **AMI**, **golden image**, **immutable**, **cattle, not pets**.

## Clean up
```bash
make down ENV=staging TOOL=packer
make image-clean YES=1
```
<details><summary>What make runs</summary>

```bash
aws ec2 describe-images --region $AWS_REGION --owners self --filters Name=tag:role,Values=web-image --query 'Images[].ImageId' --output text
# for each image id and its snapshots:
aws ec2 deregister-image --region $AWS_REGION --image-id <ami>
aws ec2 delete-snapshot --region $AWS_REGION --snapshot-id <snap>
```
</details>

**You should see:** `Destroy complete! Resources: 9 destroyed.`, then `Deregistered ami-...` and `Deleted snap-...`. Without `YES=1` it asks first.

## Check yourself
1. Mutable or immutable: how do you change each kind of server?
2. Why is `config.json` not in the image?
3. When do you bake a new image instead of running Ansible?

<details><summary>Answers</summary>

1. Mutable: change it in place. Immutable: bake a new image and replace the server.
2. It differs per instance (id, deploy time), so it is written at first boot.
3. When the change belongs on every server, so new servers start with it too.
</details>

Next: [06 Kubernetes](06-kubernetes.md).
