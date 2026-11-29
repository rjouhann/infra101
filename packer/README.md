# Packer: bake the server once, boot it many times

Ansible installs nginx on a running server. Packer does the same work **before** any server exists and
saves the result as an **AMI** (Amazon Machine Image: a disk snapshot a new instance boots from). Terraform
then launches instances from that image: nginx and the page are already there at first boot.

## Key ideas

- **Golden image**: one tested, versioned image that every server starts from. Same bits everywhere,
  so staging and prod cannot drift apart.
- **Immutable servers ("cattle, not pets")**: you never log in to fix or patch a server. To change
  something, bake a new image and replace the instances. Mutable servers ("pets") are configured and
  patched in place over time, which is what Ansible, Puppet and Chef usually do.
- **Trade-off**: boot is fast and predictable (nothing to install, nothing that can fail halfway), but
  every change means a new image build (a few minutes) and a replacement. Configuration tools are quicker
  for small changes but a server's state depends on its history.
- **What still differs per instance**: the image holds only what is the same everywhere (nginx, the page).
  `config.json` (environment, hostname, instance id, deploy time) is written at first boot by the
  `user_data` script in `terraform/main.tf`.

## How it works here

1. `packer/web.pkr.hcl` starts a temporary t3.micro from the latest Amazon Linux 2023, installs nginx,
   copies `app/index.html`, stops the machine, saves the AMI, then deletes everything temporary.
2. Everything Packer creates is tagged `project=terraform-ansible-demo` (the AMI also `role=web-image`).
   The IAM policy only allows acting on tagged resources.
3. With `TOOL=packer`, Terraform picks the newest AMI tagged `role=web-image` and launches from it.

## Run it

```bash
make image                          # bake the AMI (about 4 minutes)
make deploy ENV=staging TOOL=packer # Terraform launches from the image; nothing to configure afterwards
make down ENV=staging TOOL=packer   # destroy the instance
make image-clean                    # delete the AMIs and their snapshots (YES=1 skips the question)
```

Tested end to end: bake, deploy, page shows `"tool": "packer"`, `make patch` runs on the instance, destroy,
`make image-clean` leaves no AMI, snapshot, key pair or security group behind. For the full chain with Ansible,
see [learn/12-pipeline.md](../learn/12-pipeline.md).

## Cost

The instance follows the Free Tier like the other tools. The AMI is stored as an EBS snapshot, which costs
a small amount per GB per month (a few cents for this 8 GB image) as long as it exists. Each `make image`
adds a new AMI, so run `make image-clean` when you are done.
