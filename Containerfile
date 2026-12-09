#
# Containerfile: the ZeSDR builder image: Ubuntu with the board's toolchains
#
# Copyright (c) 2026 Milosch Meriac <meriac@bitqan.ae>
#    developed at Bitqan Systems Design (bitqan.ae)
#         From Idea to Manufacturable Product
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# SPDX-License-Identifier: Apache-2.0
#

# Built by the Makefile (make image), which fetches the downloads into
# cache/ and binds it at /cache. One stage, Ubuntu with the packages the
# board's build runs, which build the toolchains too; everything the image
# adds beyond them is below /opt:
#
#   /opt/zesdr/sdk       Buildroot's SDK: the Linux cross toolchain (musl)
#                        and Go
#   /opt/arm-none-eabi   Arm's arm-none-eabi toolchain
#
# Both are cut to what the board's build uses and stripped, each in the
# step that makes it, so that nothing deleted reaches a layer; their
# programs need no library beyond the base's (libc, libgcc_s, libstdc++,
# libzstd), which check-runtime.sh holds the image to. The scripts and the
# configuration are bound into the steps that use them, never copied.

FROM docker.io/library/ubuntu:26.04
ARG BUILDROOT_VERSION
ARG HEADERS_VERSION
ARG ARM_NAME
ARG VERSION

# The packages the board's build runs, without their documents, manual pages
# and translations: Buildroot's host needs, among them the computer's gcc
# and g++, which Buildroot and the kernel build their host programs with,
# and CMake, so that Buildroot builds none of its own; the kernel's
# (libssl-dev); the radio server's generator (protoc, with Protocol Buffers'
# own .proto files, libprotobuf-dev); the image's tools (mksquashfs,
# fakeroot); the loader's (tclsh and PyYAML, python3-yaml); git, curl and
# full bash. Every Python package the build imports is Ubuntu's: the image
# has no pip.
RUN printf '%s\n' 'path-exclude=/usr/share/doc/*' \
        'path-include=/usr/share/doc/*/copyright' 'path-exclude=/usr/share/man/*' \
        'path-exclude=/usr/share/info/*' 'path-exclude=/usr/share/locale/*' \
        > /etc/dpkg/dpkg.cfg.d/zesdr-builder && \
    apt-get update && apt-get install -y --no-install-recommends \
        bash bc build-essential bzip2 ca-certificates cpio curl \
        cmake debianutils diffutils fakeroot file findutils gawk git gzip libprotobuf-dev \
        libssl-dev make patch perl protobuf-compiler python3 python3-yaml rsync sed \
        squashfs-tools tar tcl unzip wget xz-utils && \
    rm -rf /var/lib/apt/lists/*

# Buildroot builds the toolchain's configuration, its downloads in the bound
# cache: the toolchain and Go alone first, then its host tree is stripped
# of what the build never reads (documents, LTO, gcov and the C++ module
# server, which no package of the board uses, Go's tests of its standard
# library), and only then make sdk, whose host finalisation rewrites the
# programs' RPATH with patchelf: strip breaks a program that patchelf has
# changed. The relocatable SDK is unpacked at /opt/zesdr/sdk. The build
# runs as root, which configure scripts refuse unless told; the target's
# sysroot stays as Buildroot made it.
RUN --mount=type=bind,source=configs,target=/builder/configs \
    --mount=type=bind,source=scripts,target=/builder/scripts \
    export FORCE_UNSAFE_CONFIGURE=1 BR2_DL_DIR=/cache/dl && \
    tar -xJf /cache/buildroot-${BUILDROOT_VERSION}.tar.xz -C /tmp && \
    make -C /tmp/buildroot-${BUILDROOT_VERSION} O=/tmp/out \
        BR2_DEFCONFIG=/builder/configs/toolchain_defconfig defconfig && \
    make -C /tmp/out toolchain host-go && \
    rm -rf /tmp/out/host/share/doc /tmp/out/host/share/man \
        /tmp/out/host/share/info /tmp/out/host/share/locale \
        /tmp/out/host/lib/go/test /tmp/out/host/lib/go/doc \
        /tmp/out/host/bin/*-lto-dump /tmp/out/host/bin/*-gcov* \
        /tmp/out/host/libexec/gcc/*/*/lto1 \
        /tmp/out/host/libexec/gcc/*/*/g++-mapper-server && \
    find /tmp/out/host/lib/go/src -type d -name testdata -prune -exec rm -rf {} + && \
    find /tmp/out/host/lib/go/src -name '*_test.go' -delete && \
    /builder/scripts/strip-host.sh /tmp/out/host && \
    make -C /tmp/out sdk && \
    mkdir -p /opt/zesdr/sdk && \
    tar -xzf /tmp/out/images/arm-buildroot-linux-musleabihf_sdk-buildroot.tar.gz \
        -C /opt/zesdr/sdk --strip-components=1 && \
    /opt/zesdr/sdk/relocate-sdk.sh && \
    rm -rf /opt/zesdr/sdk/share/doc /opt/zesdr/sdk/share/man /opt/zesdr/sdk/share/info \
        /opt/zesdr/sdk/share/locale /tmp/out /tmp/buildroot-${BUILDROOT_VERSION}

# Arm's toolchain, checked by the Makefile against its SHA-256, unpacked;
# every multilib but the loader's goes, and all the loader, plain C, never
# uses: the debugger, the documents, C++ and Fortran, LTO, gcov and gprof.
# The rest is stripped.
RUN --mount=type=bind,source=scripts,target=/builder/scripts \
    mkdir -p /opt/arm-none-eabi && \
    tar -xJf /cache/arm/${ARM_NAME} -C /opt/arm-none-eabi --strip-components=1 && \
    cd /opt/arm-none-eabi && \
    rm -rf share lib/python* bin/arm-none-eabi-gdb* bin/arm-none-eabi-g++ \
        bin/arm-none-eabi-c++ bin/arm-none-eabi-gfortran bin/arm-none-eabi-lto-dump \
        bin/arm-none-eabi-gcov* bin/arm-none-eabi-gprof bin/arm-none-eabi-gstack* \
        libexec/gcc/arm-none-eabi/*/cc1plus libexec/gcc/arm-none-eabi/*/f951 \
        libexec/gcc/arm-none-eabi/*/lto1 arm-none-eabi/include/c++ && \
    find arm-none-eabi/lib lib/gcc \( -name 'libstdc++*' -o -name 'libsupc++*' \
        -o -name 'libgfortran*' \) -delete && \
    /builder/scripts/prune-multilibs.sh /opt/arm-none-eabi \
        -mcpu=cortex-a9 -marm -mfloat-abi=soft && \
    /builder/scripts/strip-host.sh /opt/arm-none-eabi

# Every program and library of /opt finds each library it needs.
RUN --mount=type=bind,source=scripts,target=/builder/scripts \
    /builder/scripts/check-runtime.sh /opt

# The toolchains after the system's programs, so that the SDK's own host
# tools never stand in for Ubuntu's; ZESDR_BUILDER says a build runs here,
# and the versions the Linux toolchain was made of, which a Linux build
# holds its own to.
ENV PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/opt/zesdr/sdk/bin:/opt/arm-none-eabi/bin \
    LANG=C.UTF-8 GOTOOLCHAIN=local ZESDR_BUILDER=${VERSION} \
    ZESDR_BUILDER_BUILDROOT=${BUILDROOT_VERSION} ZESDR_BUILDER_HEADERS=${HEADERS_VERSION}
LABEL org.opencontainers.image.title="zesdr-builder" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.source="https://github.com/ZeSDR/ZeSDR-builder" \
      org.opencontainers.image.description="The toolchains the board's software of ZeSDR is built with"
CMD ["/bin/bash"]
