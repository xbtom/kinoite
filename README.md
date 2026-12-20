# image-template

This repository is meant to be a template for building your own custom [bootc](https://github.com/bootc-dev/bootc) image. This template is the recommended way to make customizations to any image published by the Universal Blue Project.

# Community

If you have questions about this template after following the instructions, try the following spaces:

- [Universal Blue Forums](https://universal-blue.discourse.group/)
- [Universal Blue Discord](https://discord.gg/WEu6BdFEtp)
- [bootc discussion forums](https://github.com/bootc-dev/bootc/discussions) - This is not an Universal Blue managed space, but is an excellent resource if you run into issues with building bootc images.

# How to Use

To get started on your first bootc image, simply read and follow the steps in the next few headings.
If you prefer instructions in video form, TesterTech created an excellent tutorial, embedded below.

[![Video Tutorial](https://img.youtube.com/vi/IxBl11Zmq5w/0.jpg)](https://www.youtube.com/watch?v=IxBl11Zmq5wE)

## Step 0: Prerequisites

These steps assume you have the following:

- A Github Account
- A machine running a bootc image (e.g. Bazzite, Bluefin, Aurora, or Fedora Atomic)
- Experience installing and using CLI programs

## Step 1: Preparing the Template

### Step 1a: Copying the Template

Select `Use this Template` on this page. You can set the name and description of your repository to whatever you would like, but all other settings should be left untouched.

Once you have finished copying the template, you need to enable the Github Actions workflows for your new repository.
To enable the workflows, go to the `Actions` tab of the new repository and click the button to enable workflows.

### Step 1b: Cloning the New Repository

Here I will defer to the much superior GitHub documentation on the matter. You can use whichever method is easiest.
[GitHub Documentation](https://docs.github.com/en/repositories/creating-and-managing-repositories/cloning-a-repository)

Once you have the repository on your local drive, proceed to the next step.

## Step 2: Initial Setup

### Step 2a: Creating a Cosign Key

Container signing is important for end-user security and is enabled on all Universal Blue images. By default the image builds _will fail_ if you don't.

First, install the [cosign CLI tool](https://edu.chainguard.dev/open-source/sigstore/cosign/how-to-install-cosign/#installing-cosign-with-the-cosign-binary)
With the cosign tool installed, run inside your repo folder:

```bash
COSIGN_PASSWORD="" cosign generate-key-pair
```

The signing key will be used in GitHub Actions and will not work if it is password protected.

> [!WARNING]
> Be careful to _never_ accidentally commit `cosign.key` into your git repo. If this key goes out to the public, the security of your repository is compromised.

Next, you need to add the key to GitHub. This makes use of GitHub's secret signing system.

<details>
    <summary>Using the Github Web Interface (preferred)</summary>

Go to your repository settings, under `Secrets and Variables` -> `Actions`
![image](https://user-images.githubusercontent.com/1264109/216735595-0ecf1b66-b9ee-439e-87d7-c8cc43c2110a.png)
Add a new secret and name it `SIGNING_SECRET`, then paste the contents of `cosign.key` into the secret and save it. Make sure it's the .key file and not the .pub file. Once done, it should look like this:
![image](https://user-images.githubusercontent.com/1264109/216735690-2d19271f-cee2-45ac-a039-23e6a4c16b34.png)

</details>
<details>
<summary>Using the Github CLI</summary>

If you have the `github-cli` installed, run:

```bash
gh secret set SIGNING_SECRET < cosign.key
```

</details>

### Step 2b: Choosing Your Base Image

The base image is selected by `BASE_IMAGE` in the `Containerfile`, and `FEDORA_MAJOR_VERSION` must match the Fedora release of that base image (the build fails if they do not match). This image is based on `quay.io/fedora/fedora-kinoite` and builds the NVIDIA open kernel driver from RPM Fusion against the kernel shipped by the base image.

`BASE_IMAGE` is pinned by digest (`quay.io/fedora/fedora-kinoite:45@sha256:...`) and [Renovate](https://docs.renovatebot.com/) keeps it up to date, as configured in `.github/renovate.json5`. This needs the [Renovate GitHub App](https://github.com/apps/renovate) (or a self-hosted Renovate) to be enabled for the repository.

- When upstream rebuilds the tag, Renovate opens a pull request that refreshes the digest. It is merged automatically once the pull request build passes.
- A new Fedora major release is proposed in a separate "Fedora release" pull request that bumps `FEDORA_MAJOR_VERSION` and the tag of `BASE_IMAGE` together. It is **never** merged automatically. It builds against the plain tag, and Renovate pins the new digest again right after you merge it.
- The Fedora release is tracked through [endoflife.date](https://endoflife.date/fedora) rather than the base image tags, because the registry also publishes numeric tags for the next branched release and for rawhide; this way only stable (GA) releases are proposed.

> **Note:** Registries such as quay.io can drop the superseded manifest of a tag soon after upstream rebuilds it, so a pinned digest may stop resolving (`manifest unknown`) when the Renovate pull request is not merged in time. If a build fails like that, merge the open Renovate digest pull request.

For a base image, you can choose any of the Universal Blue images or start from a Fedora Atomic system. Below this paragraph is a dropdown with a non-exhaustive list of potential base images.

<details>
    <summary>Base Images</summary>

- Bazzite: `ghcr.io/ublue-os/bazzite:stable`
- Aurora: `ghcr.io/ublue-os/aurora:stable`
- Bluefin: `ghcr.io/ublue-os/bluefin:stable`
- Universal Blue Base: `ghcr.io/ublue-os/base-main:latest`
- Fedora: `quay.io/fedora/fedora-bootc:44`
- Fedora Kinoite (ostree desktop): `quay.io/fedora-ostree-desktops/kinoite:44`

You can find more Universal Blue images on the [packages page](https://github.com/orgs/ublue-os/packages).

</details>

If you don't know which image to pick, choosing the one your system is currently on is the best bet for a smooth transition. To find out what image your system currently uses, run the following command:

```bash
sudo bootc status
```

This will show you all the info you need to know about your current image. The image you are currently on is displayed after `Booted image:`. If you use a different base image, set `BASE_IMAGE` in the `Containerfile` and keep `FEDORA_MAJOR_VERSION` matched to its Fedora release. The image name is also used by the Renovate rules in `.github/renovate.json5`, so update it there as well.

### Step 2c: Changing Names

Change the `IMAGE_NAME` and `REPO_ORGANIZATION` variable inside the `image-template.env`

To commit and push all the files changed and added in step 2 into your Github repository:

```bash
git add Containerfile image-template.env cosign.pub
git commit -m "Initial Setup"
git push
```

Once pushed, go look at the Actions tab on your Github repository's page. The green checkmark should be showing on the top commit, which means your new image is ready!

## Step 3: Switch to Your Image

From your bootc system, run the following command substituting in your Github username and image name where noted.

```bash
sudo bootc switch ghcr.io/<username>/<image_name>
```

This should queue your image for the next reboot, which you can do immediately after the command finishes. You have officially set up your custom image! See the following section for an explanation of the important parts of the template for customization.

# Repository Contents

## Containerfile

The [Containerfile](./Containerfile) defines the operations used to customize the selected image.This file is the entrypoint for your image build, and works exactly like a regular podman Containerfile. For reference, please see the [Podman Documentation](https://docs.podman.io/en/latest/Introduction.html).

## build_files

The [build_files](./build_files) directory contains the scripts used to customize the image. Each script has a **single responsibility**, so it can be read, tested, and reused in isolation.

The scripts are grouped by **build stage**, matching the stages of the `Containerfile`, and the step scripts are prefixed with a number so that `ls` shows their execution order:

```
build_files/
├── build.sh                        # entrypoint: sequences the final image stage
├── build-kernel-modules.sh         # entrypoint: sequences the kernel-builder stage
├── kernel-builder/                 # runs only in the kernel-builder stage
│   ├── 10-install-kernel-build-deps.sh
│   ├── 20-build-mechrevo-modules.sh
│   └── 30-build-ryzen-smu-module.sh
├── ryzenadj-builder/               # runs only in the ryzenadj-builder stage
│   └── 10-build-ryzenadj.sh
├── lib/                            # helpers sourced by the step scripts (not a stage)
│   └── network.sh
└── image/                          # runs only in the final image stage
    ├── 10-remove-unneeded-packages.sh
    ├── 20-install-base-packages.sh
    ├── 25-install-extra-packages.sh
    ├── 30-install-nvidia-driver.sh
    ├── 35-install-nvidia-container-toolkit.sh
    ├── 40-install-kernel-modules.sh
    ├── 50-sign-kernel-modules.sh
    ├── 55-remove-build-toolchain.sh
    ├── 60-build-initramfs.sh
    ├── 70-install-tuxedo-control-center.sh
    └── 80-clean-image.sh
```

The Containerfile calls the two entrypoint scripts, which contain no build logic of their own — they just sequence the focused steps (the small `ryzenadj-builder` stage runs its single step script directly):

- `build.sh` — sequences the customization of the final image.
- `build-kernel-modules.sh` — sequences the kernel module build stage.

| Script                                           | Responsibility                                                        |
| ------------------------------------------------ | --------------------------------------------------------------------- |
| `image/10-remove-unneeded-packages.sh`           | Remove packages that are not needed in the final image.               |
| `image/20-install-base-packages.sh`              | Install the additional base packages.                                 |
| `image/25-install-extra-packages.sh`             | Install extra packages the base image does not ship (e.g. distrobox). |
| `image/30-install-nvidia-driver.sh`              | Install the NVIDIA open driver from RPM Fusion.                       |
| `image/35-install-nvidia-container-toolkit.sh`   | Install the NVIDIA Container Toolkit and enable CDI auto-refresh.     |
| `image/40-install-kernel-modules.sh`             | Install the prebuilt Mechrevo / ryzen_smu modules into the image.     |
| `image/50-sign-kernel-modules.sh`                | Sign the out-of-tree kernel modules with the MOK key.                 |
| `image/55-remove-build-toolchain.sh`             | Drop the kernel module build toolchain from the image.                |
| `image/60-build-initramfs.sh`                    | Build the initramfs with dracut.                                      |
| `image/70-install-tuxedo-control-center.sh`      | Install the TUXEDO Control Center.                                    |
| `image/80-clean-image.sh`                        | Remove build artifacts and caches from the image.                     |
| `kernel-builder/10-install-kernel-build-deps.sh` | Install the kernel module build toolchain.                            |
| `kernel-builder/20-build-mechrevo-modules.sh`    | Build the Mechrevo (TUXEDO) kernel modules.                           |
| `kernel-builder/30-build-ryzen-smu-module.sh`    | Build the ryzen_smu kernel module.                                    |
| `ryzenadj-builder/10-build-ryzenadj.sh`          | Build the RyzenAdj binary from its latest tagged release.             |
| `lib/network.sh`                                 | Shared helpers that retry transient network failures.                 |

To add a new customization, create a dedicated script in the matching stage directory and call it from that stage's entrypoint (`build.sh` or `build-kernel-modules.sh`) instead of inlining logic into the orchestrator.

Steps that download anything from an external server (`curl`, `git clone`, ...) must go through the helpers in [`lib/network.sh`](./build_files/lib/network.sh) — `fetch`, `git_clone` and `git_latest_tag` — instead of calling those tools directly. They retry transient failures (DNS hiccups, flaky mirrors, rate limiting, 5xx errors, stalled transfers), so one bad moment on a third-party host does not fail the whole image build.

## build.yml

The [build.yml](./.github/workflows/build.yml) Github Actions workflow creates your custom OCI image and publishes it to the Github Container Registry (GHCR). By default, the image name will match the Github repository name.

# Building Disk Images

This template provides an out of the box workflow for creating disk images (ISO, qcow, raw) for your custom OCI image which can be used to directly install onto your machines.

This template provides a way to upload the disk images that is generated from the workflow to a S3 bucket. The disk images will also be available as an artifact from the job, if you wish to use an alternate provider. To upload to S3 we use [rclone](https://rclone.org/) which is able to use [many S3 providers](https://rclone.org/s3/).

## Setting Up ISO Builds

The [build-disk.yml](./.github/workflows/build-disk.yml) Github Actions workflow creates a disk image from your OCI image by utilizing the [bootc-image-builder](https://osbuild.org/docs/bootc/). In order to use this workflow you must complete the following steps:

1. Modify `disk_config/iso-kde.toml` to point to your custom container image before generating an ISO image.
2. If you changed your image name from the default in `build.yml` then in the `build-disk.yml` file edit the `IMAGE_REGISTRY`, `IMAGE_NAME` and `DEFAULT_TAG` environment variables with the correct values. If you did not make changes, skip this step.
3. Finally, if you want to upload your disk images to S3 then you will need to add your S3 configuration to the repository's Action secrets. This can be found by going to your repository settings, under `Secrets and Variables` -> `Actions`. You will need to add the following

- `S3_PROVIDER` - Must match one of the values from the [supported list](https://rclone.org/s3/)
- `S3_BUCKET_NAME` - Your unique bucket name
- `S3_ACCESS_KEY_ID` - It is recommended that you make a separate key just for this workflow
- `S3_SECRET_ACCESS_KEY` - See above.
- `S3_REGION` - The region your bucket lives in. If you do not know then set this value to `auto`.
- `S3_ENDPOINT` - This value will be specific to the bucket as well.

Once the workflow is done, you'll find the disk images either in your S3 bucket or as part of the summary under `Artifacts` after the workflow is completed.

# Artifacthub

This template comes with the necessary tooling to index your image on [artifacthub.io](https://artifacthub.io). Use the `artifacthub-repo.yml` file at the root to verify yourself as the publisher. This is important to you for a few reasons:

- The value of artifacthub is it's one place for people to index their custom images, and since we depend on each other to learn, it helps grow the community.
- You get to see your pet project listed with the other cool projects in Cloud Native.
- Since the site puts your README front and center, it's a good way to learn how to write a good README, learn some marketing, finding your audience, etc.

[Discussion Thread](https://universal-blue.discourse.group/t/listing-your-custom-image-on-artifacthub/6446)

# Justfile Documentation

The `Justfile` contains various commands and configurations for building and managing container images and virtual machine images using Podman and other utilities. It is also used inside Github Actions.

## Required Utilities

Container build:

- [just](https://just.systems/man/en/introduction.html)
- [podman](https://docs.podman.io/en/latest)
- [jq](https://jqlang.org)

These are usually preinstalled on Universal Blue's Bootc Images.

Linting:

- shfmt
- shellcheck

## Environment Variables

These are all sourced from the `image-template.env` file.

- `image_name`: The name of the image (default: "image-template").
- `default_tag`: The default tag for the image (default: "latest").
- `bib_image`: The Bootc Image Builder (BIB) image (default: "quay.io/centos-bootc/bootc-image-builder:latest").

## Building The Image

All these recipes will work (with default values) without supplying any arguments to them, e.g. `just build`

### `just build`

Builds a container image using Podman.

```bash
just build $target_image $tag
```

Arguments:

- `$target_image`: The tag you want to apply to the image (default: `$image_name`).
- `$tag`: The tag for the image (default: `$default_tag`).

### Rechunking

We can flatten the layers of container images to make sure there isn't a single huge layer when your image gets published.
This does not make your image faster to download, just provides better resumability.

#### `just ostree-rechunk`

Rechunks the existing Image with [rpm-ostree](https://coreos.github.io/rpm-ostree/build-chunked-oci/)

```bash
just ostree-rechunk $target_image $tag
```

#### `just rechunk`

Rechunks the existing Image with [chunkah](https://github.com/coreos/chunkah), this is probably gonna be the default here at some point, try it out, it's cool.

```bash
just rechunk $target_image $tag
```

### Switching to the locally built image for testing

The image has to be in the containers-storage owned by root, to be able to rebase to it, see the `_rootful_load_image` recipe.

`sudo just build` and `sudo just ostree-rechunk` builds directly as root and allows you to skip the transfer to the root containers-storage.

You can rebase to all the images that are in your containers-storage:

```
sudo podman image list --filter=label=containers.bootc=1
```

See [man bootc switch](https://bootc.dev/bootc/man/bootc-switch.8.html) for more info.

```
sudo bootc switch --transport containers-storage localhost/myimage:latest
```

and reboot your system!

## Building and Running Virtual Machines and ISOs

The below commands all build QCOW2 images. To produce or use a different type of image, substitute in the command with that type in the place of `qcow2`. The available types are `qcow2`, `iso`, and `raw`.

### `just build-qcow2`

Builds a QCOW2 virtual machine image.

```bash
just build-qcow2 $target_image $tag
```

### `just rebuild-qcow2`

Rebuilds a QCOW2 virtual machine image.

```bash
just rebuild-vm $target_image $tag
```

### `just run-vm-qcow2`

Runs a virtual machine from a QCOW2 image.

```bash
just run-vm-qcow2 $target_image $tag
```

### `just spawn-vm`

Runs a virtual machine using systemd-vmspawn.

```bash
just spawn-vm rebuild="0" type="qcow2" ram="6G"
```

## File Management

### `just check`

Checks the syntax of all `.just` files and the `Justfile`.

### `just fix`

Fixes the syntax of all `.just` files and the `Justfile`.

### `just clean`

Cleans the repository by removing build artifacts.

### `just lint`

Runs shell check on all Bash scripts.

### `just format`

Runs shfmt on all Bash scripts.

## Additional resources

For additional driver support, ublue maintains a set of scripts and container images available at [ublue-akmod](https://github.com/ublue-os/akmods). These images include the necessary scripts to install multiple kernel drivers within the container (Nvidia, OpenRazer, Framework...). The documentation provides guidance on how to properly integrate these drivers into your container image.

## Community Examples

These are images derived from this template (or similar enough to this template). Reference them when building your image!

- [m2Giles' OS](https://github.com/m2giles/m2os)
- [bOS](https://github.com/bsherman/bos)
- [Homer](https://github.com/bketelsen/homer/)
- [Amy OS](https://github.com/astrovm/amyos)
- [VeneOS](https://github.com/Venefilyn/veneos)
