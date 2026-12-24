# Kinoite

This repository builds a Fedora Kinoite [bootc](https://github.com/bootc-dev/bootc) image with Mechrevo laptop kernel modules, the NVIDIA open driver, RyzenAdj, and TUXEDO Control Center.

The base image and Fedora release are pinned in the `Containerfile`; Renovate tracks their updates. Build settings such as the image name are read from `image-template.env`. The GitHub Actions workflow builds and publishes the image to GHCR.

To switch a bootc system to the published image, run `bootc switch` with its GHCR image reference:

```bash
sudo bootc switch ghcr.io/<owner>/kinoite:latest
```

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
│   ├── kernel.sh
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
| `lib/kernel.sh`                                  | Resolve the installed kernel version for build steps.                  |
| `lib/network.sh`                                 | Shared helpers that retry transient network failures.                 |

To add a new customization, create a dedicated script in the matching stage directory and call it from that stage's entrypoint (`build.sh` or `build-kernel-modules.sh`) instead of inlining logic into the orchestrator.

Steps that download anything from an external server (`curl`, `git clone`, ...) must go through the helpers in [`lib/network.sh`](./build_files/lib/network.sh) — `fetch`, `git_clone` and `git_latest_tag` — instead of calling those tools directly. They retry transient failures (DNS hiccups, flaky mirrors, rate limiting, 5xx errors, stalled transfers), so one bad moment on a third-party host does not fail the whole image build.

## build.yml

The [build.yml](./.github/workflows/build.yml) Github Actions workflow creates your custom OCI image and publishes it to the Github Container Registry (GHCR). By default, the image name will match the Github repository name.

# Building Disk Images

This repository includes a workflow for creating disk images (ISO, qcow, raw) from the published OCI image.

The workflow can upload generated disk images to an S3 bucket using [rclone](https://rclone.org/s3/), or retain them as job artifacts.

## Setting Up ISO Builds

The [build-disk.yml](./.github/workflows/build-disk.yml) Github Actions workflow creates a disk image from your OCI image by utilizing the [bootc-image-builder](https://osbuild.org/docs/bootc/). In order to use this workflow you must complete the following steps:

1. Modify `disk_config/iso-kde.toml` to point to your custom container image before generating an ISO image.
2. If you changed your image name from the default in `build.yml` then in the `build-disk.yml` file edit the `IMAGE_REGISTRY`, `IMAGE_NAME` and `DEFAULT_TAG` environment variables with the correct values. If you did not make changes, skip this step.
3. Finally, if you want to upload your disk images to S3 then you will need to add your S3 configuration to the repository's Action secrets. This can be found by going to your repository settings, under `Secrets and Variables` -> `Actions`. You will need to add the following

- `S3_PROVIDER` - Must match one of the values from the [supported list](https://rclone.org/s3/)
- `S3_BUCKET_NAME` - Your unique bucket name
- `S3_ACCESS_KEY_ID` - It is recommended to make a separate key just for this workflow
- `S3_SECRET_ACCESS_KEY` - See above.
- `S3_REGION` - The region your bucket lives in. If you do not know then set this value to `auto`.
- `S3_ENDPOINT` - This value will be specific to the bucket as well.

Once the workflow is done, you'll find the disk images either in your S3 bucket or as part of the summary under `Artifacts` after the workflow is completed.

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

- `image_name`: The name of the image (default: "kinoite").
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
