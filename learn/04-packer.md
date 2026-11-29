# 04. Packer: bake the server once, boot it many times

> **You will learn:** the difference between configuring a running server and booting from a ready-made image.
> **Time:** about 15 minutes (3 to 5 to bake, 2 to deploy) · **Cost:** about 1 cent per hour, plus a few cents a month for the image · **Creates in AWS:** a temporary builder (deleted), 1 image (AMI) and its snapshot, then 1 EC2 instance and a DNS record

## Before you start
- `brew install packer` and the one-time setup in [00 Start here](00-start-here.md).
- Reference: [packer/README.md](../packer/README.md).

## Steps
1. **Bake the image.** Packer starts a temporary machine, installs nginx, copies the page, saves an image and deletes the machine.
   ```bash
   make image
   ```
   **You should see:** `==> amazon-ebs.web: ...` lines for about 4 minutes, then `AMIs were created:` with an id like `ami-0123456789abcdef0`.
2. **Find the image.** It is tagged `role=web-image`. This raw `aws` command runs outside make, so first run `export AWS_PROFILE=<your profile>`.
   ```bash
   aws ec2 describe-images --region eu-north-1 --owners self --filters Name=tag:role,Values=web-image \
     --query 'Images[].[ImageId,Name]' --output text
   ```
   **You should see:** one line with the id and a name like `tf-ansible-web-1764...`.
3. **Deploy from the image.** Terraform picks the newest image with that tag.
   ```bash
   make deploy ENV=staging TOOL=packer
   ```
   **You should see:** `Apply complete!`, then `nothing to configure: the image is baked`.
4. **Open the page.**
   ```bash
   make url ENV=staging TOOL=packer
   ```
   **You should see:** the page, footer `packer`. Nginx was already there at first boot.
5. **Ask the tool to configure.**
   ```bash
   make configure ENV=staging TOOL=packer
   ```
   **You should see:** `nothing to configure: the image is baked`.

## Break it on purpose
1. Change the page by hand, then `exit`.
   ```bash
   make ssh ENV=staging TOOL=packer
   ```
   ```bash
   echo "I was here" | sudo tee /usr/share/nginx/html/index.html
   ```
   Reload the browser: the page is replaced, and no tool will repair it.
2. Do what immutable teams do: replace the server.
   ```bash
   make down ENV=staging TOOL=packer
   make deploy ENV=staging TOOL=packer
   ```
   **You should see:** the original page, from a fresh machine.

## What just happened
- With Ansible, Puppet and Chef the machine booted empty and a tool configured it. Packer did that work **before** any machine existed.
- The result is a **golden image**: every instance from it is identical. Servers become **immutable**: you bake a new image and replace machines, you do not fix them.
- Boot is fast and cannot fail halfway through an install. The price: every change needs a new image.
- The page is in the image. `config.json` (instance id, deploy time) differs per instance, so a small Terraform `user_data` script writes it at first boot.

## In real life
- Teams bake images in a pipeline on every change, and rebuild on a schedule for security patches. Servers sit behind a load balancer, and replacing one means launching a new one.
- Packer often runs Ansible inside the bake. Step 12 chains them.
- Words to know: **AMI**, **golden image**, **immutable**, **cattle, not pets**.
- Old images pile up and cost a little, so teams delete them on a schedule.

## Clean up
```bash
make down ENV=staging TOOL=packer
make image-clean
```
**You should see:** `Destroy complete!`, then `Will deregister: ami-...` and a question. Answer `y`. Then `Deregistered ami-...` and `Deleted snap-...`.

## Check yourself
1. What is the difference between a mutable and an immutable server?
2. Why is `config.json` not part of the image?
3. Why run `make image-clean` after this step?

<details><summary>Answers</summary>

1. A mutable server is changed in place over time. An immutable one is never changed: you replace it from a new image.
2. It differs for each instance (id, deploy time), so it is written at first boot.
3. The image and its snapshot keep costing a few cents a month while they exist.
</details>

Next: [05 Helm](05-helm.md).
