[![image](https://github.com/ZeSDR/ZeSDR-builder/actions/workflows/image.yml/badge.svg)](https://github.com/ZeSDR/ZeSDR-builder/actions/workflows/image.yml)

# ZeSDR-builder

The container image ZeSDR's board software is built in: Ubuntu 26.04 with the two cross toolchains
the build needs, prebuilt, so that a build of ZeSDR compiles only what runs on the board (the
Linux kernel, its root filesystem, the radio server and the loader), never a compiler.

The image holds:

- **The Linux toolchain**, for the board's Cortex-A9 with NEON and musl, built by
  [Buildroot](https://buildroot.org) into a relocatable SDK at `/opt/zesdr/sdk`, with the kernel
  headers of the kernel ZeSDR builds. ZeSDR's Buildroot takes it as an external toolchain.
- **Go**, the Go project's release for the image's architecture, in the SDK, which builds the
  radio server for the board.
- **The loader's toolchain**, Arm's `arm-none-eabi` GNU toolchain at `/opt/arm-none-eabi`, cut to
  the one multilib the loader is built for.
- **The packages the build runs:** Buildroot's host tools with CMake, Python 3, protoc with
  Protocol Buffers' own `.proto` files, mksquashfs, fakeroot, tclsh and bash, and the Python packages the build imports, each Ubuntu's own
  (`python3-yaml`): the image has no pip.

The image works on nothing of the computer's but the directories a build binds into it, and uses
no Python environment of the computer's.

Every program in it is stripped, and documents, manual pages and translations are left out. It is
built for amd64 and arm64, both under one name.

## Building

The build runs on Linux and on macOS, with GNU make and podman:

```sh
make depend     # podman, curl and git, on Linux uidmap too, installed when missing (apt, or Homebrew on macOS)
make image      # the image for this computer's architecture
make shell      # bash in the image, the working directory bound
```

`make` alone lists every target and its variables. `make sources` fetches the downloads into
`cache/`, each only when it is missing, and checks every one of them in one go against
[SHA256SUMS](SHA256SUMS), the one list of their hashes. `make image` runs it first.

On macOS podman runs its containers in a Linux machine of its own, which `make depend` makes and
starts; the repository must lie below the home directory, which the machine shares.

## Publishing

The CI builds the image for amd64 and arm64, each on a runner of its own architecture
([build.yml](.github/workflows/build.yml)), at every push and pull request
([image.yml](.github/workflows/image.yml)). A tag `v*` also pushes both to the GitHub Container
Registry and joins them under one name, `ghcr.io/zesdr/zesdr-builder` with the tag's version
(`v0.1` gives `0.1`), from which podman pulls the image of the computer's architecture
([release.yml](.github/workflows/release.yml)), the one workflow that may write to the registry.
A version is pushed once: `make push` and `make manifest` refuse a checkout that is not at its
tag or has changes, and a version the registry holds already. By hand, the same is:

```sh
make push                 # on an amd64 computer, then on an arm64 one
make manifest             # IMAGE:VERSION, naming both
```

`make legal-info` writes into `build/legal-info/<arch>` the sources and licences of what the
image holds, the GPL's parts among them: Buildroot's legal-info of the toolchain, Arm's source
snapshot of its toolchain, and the list of the image's Ubuntu packages with their versions, whose
sources Ubuntu's archive holds.

## Licence

The repository's own files are under the Apache License 2.0 ([LICENSE](LICENSE)). What the image
holds keeps its own licences: [3rdparty.md](3rdparty.md). The project was developed with the help
of an AI coding agent.
