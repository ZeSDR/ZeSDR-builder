# Third-party software

The one register of the third-party software this repository's image is built from or holds.
None of it is in git: the Makefile fetches each download into `cache/` and checks it against
[SHA256SUMS](SHA256SUMS). Each keeps its own licence and notices; the repository's own files are
under the Apache License 2.0 ([LICENSE](LICENSE)). `make legal-info` collects the sources and
licences of what the image holds.

| Path | What | Source and version | Licence | How it is used |
|---|---|---|---|---|
| `cache/buildroot-2026.02.3.tar.xz` | [Buildroot](https://buildroot.org), the build system of the Linux toolchain | The release tarball, 2026.02.3 (LTS), from [buildroot.org](https://buildroot.org/downloads/), pinned in SHA256SUMS; used without changes | GPL-2.0+ | Builds, in the image's build stage, the Linux toolchain from [configs/toolchain_defconfig](configs/toolchain_defconfig) into an SDK below /opt; of Buildroot itself the SDK keeps its toolchain wrapper, `relocate-sdk.sh` and `share/buildroot` |
| `/opt/zesdr/sdk` in the image | The Linux cross toolchain: GCC, binutils, musl and their libraries (gmp, mpfr, mpc), with the host tools Buildroot builds beside it (autoconf, automake, libtool with libltdl, m4, patchelf) | The versions Buildroot 2026.02.3 pins (GCC 14.3.0, binutils 2.44), each checked by Buildroot's hash | GCC and binutils GPL-3.0+, with GCC's Runtime Library Exception for its libraries; musl MIT; gmp, mpfr, mpc LGPL-3.0+; autoconf, automake, libtool, m4 and patchelf GPL-2.0+ or GPL-3.0+, libltdl LGPL-2.1+ | Compiles the board's kernel, root filesystem and radio server |
| `cache/dl/linux/linux-7.3.6.tar.xz` | The Linux kernel's sources, for the toolchain's headers | 7.3.6 from [kernel.org](https://cdn.kernel.org/pub/linux/kernel/v7.x/), pinned in SHA256SUMS | GPL-2.0 WITH Linux-syscall-note | The kernel headers in the SDK's sysroot |
| `/opt/zesdr/sdk/lib/go` in the image | [Go](https://go.dev) | The Go project's release 1.26.3 for the image's architecture, from [go.dev](https://go.dev/dl/), checked by Buildroot's hash | BSD-3-Clause | Builds the radio server |
| `cache/arm/arm-gnu-toolchain-15.2.rel1-*-arm-none-eabi.tar.xz` | [Arm GNU Toolchain](https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads) for arm-none-eabi: GCC, binutils, newlib | 15.2.rel1, the x86_64 or the aarch64 host's tarball, from developer.arm.com, pinned in SHA256SUMS; its source snapshot the same | GCC and binutils GPL-3.0+, with GCC's Runtime Library Exception; newlib BSD-like (its COPYING.NEWLIB) | `/opt/arm-none-eabi` in the image, cut to one multilib; compiles the loader |
| `docker.io/library/ubuntu:26.04` | [Ubuntu](https://ubuntu.com)'s minimal image, the image's base, with the packages the Containerfile installs from Ubuntu's archive | The tag `26.04`; the packages' versions as `make legal-info` lists them | Each package its own; Ubuntu's licence notices in `/usr/share/doc/*/copyright` | Runs the build: make, Buildroot's host tools, Python 3 with PyYAML (`python3-yaml`), protoc, bash |
