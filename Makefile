#
# Makefile: builds the ZeSDR builder image with podman, for amd64 and arm64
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

# The targets, from the repository's root, on Linux and on macOS (GNU make
# 3.81 and later, podman; on macOS podman runs its own Linux machine):
#
#   make, make help        this list; make alone builds nothing
#   make depend            podman and what it needs, installed when missing:
#                          on Linux with sudo apt (podman, uidmap), on macOS
#                          with Homebrew, then podman's machine made and
#                          started
#   make sources           the downloads the image is built from, into
#                          cache/: Buildroot, the kernel its toolchain's
#                          headers come from, and Arm's arm-none-eabi
#                          toolchain for ARCH; each fetched only when
#                          missing, then all checked in one go against
#                          SHA256SUMS
#   make image             the image for ARCH, tagged IMAGE:VERSION-ARCH
#   make shell             bash in the image, the working directory bound,
#                          on the computer's network (--network host)
#   make push              IMAGE:VERSION-ARCH pushed to the registry
#   make manifest          IMAGE:VERSION made from the pushed images of
#                          every one of ARCHS and pushed: one name for both
#   make legal-info        build/legal-info/ARCH: the sources and
#                          licences of what the image for ARCH holds
#   make clean             build/ deleted; cache/ kept
#
# Variables:
#
#   ARCH=amd64|arm64       the image's architecture (default: this
#                          computer's); one that is not native needs
#                          podman's emulation, and builds far slower
#   IMAGE=<name>           the image's name, without its tag
#   APT_FLAGS=-y           apt's options for make depend

# The image's name and its version: the checkout's tag, as git describe
# gives it, a leading v dropped; empty in a checkout without a commit.
IMAGE   ?= ghcr.io/zesdr/zesdr-builder
VERSION := $(shell git describe --tags --always --dirty 2>/dev/null | sed 's/^v//')
ARCHS   := amd64 arm64

# The image's architecture: this computer's, unless ARCH names another.
MACHINE := $(shell uname -m)
ARCH    ?= $(if $(filter x86_64 amd64,$(MACHINE)),amd64,$(if $(filter arm64 aarch64,$(MACHINE)),arm64))

# The downloads, each a file below cache/ whose SHA-256 is its line in
# SHA256SUMS, the one list of the hashes. Buildroot, which builds the Linux
# toolchain, the SDK and Go in the image: the release ZeSDR's Linux is built
# with. The kernel tarball the toolchain's headers come from, the kernel
# ZeSDR builds, where Buildroot's download finds it. Arm GNU Toolchain for
# arm-none-eabi, the loader's compiler: a tarball per host architecture, and
# its sources.
BUILDROOT_VERSION := 2026.02.3
BUILDROOT_TARBALL := cache/buildroot-$(BUILDROOT_VERSION).tar.xz
BUILDROOT_URL     := https://buildroot.org/downloads/$(notdir $(BUILDROOT_TARBALL))
HEADERS_VERSION   := 7.3.6
HEADERS_TARBALL   := cache/dl/linux/linux-$(HEADERS_VERSION).tar.xz
HEADERS_URL       := https://cdn.kernel.org/pub/linux/kernel/v7.x/$(notdir $(HEADERS_TARBALL))
ARM_VERSION       := 15.2.rel1
ARM_SITE          := https://developer.arm.com/-/media/Files/downloads/gnu/$(ARM_VERSION)
ARM_HOST_amd64    := x86_64
ARM_HOST_arm64    := aarch64
ARM_NAME          := arm-gnu-toolchain-$(ARM_VERSION)-$(ARM_HOST_$(ARCH))-arm-none-eabi.tar.xz
ARM_TARBALL       := cache/arm/$(ARM_NAME)
ARM_SRC_TARBALL   := cache/arm/arm-gnu-toolchain-src-snapshot-$(ARM_VERSION).tar.xz
SOURCES           := $(BUILDROOT_TARBALL) $(HEADERS_TARBALL) $(ARM_TARBALL)

# The tools that differ between Linux and macOS: the SHA-256 check
# (coreutils' sha256sum, or macOS's shasum) and the package manager.
OS     := $(shell uname -s)
DEPEND_PACKAGES := podman uidmap curl git
SHA256 := $(if $(shell command -v sha256sum 2>/dev/null),sha256sum,shasum -a 256)

# The image's tag for ARCH, and podman's build: the cache bound at /cache,
# where the build finds its downloads and keeps Buildroot's, and every
# version handed over as an argument.
TAG          = $(IMAGE):$(VERSION)-$(ARCH)
BUILD_ARGS   = --platform linux/$(ARCH) --volume $(abspath cache):/cache \
               --build-arg BUILDROOT_VERSION=$(BUILDROOT_VERSION) \
               --build-arg HEADERS_VERSION=$(HEADERS_VERSION) \
               --build-arg ARM_NAME=$(ARM_NAME) --build-arg VERSION=$(VERSION)

.PHONY: help depend sources image shell push manifest legal-info clean check-version check-arch \
        check-release

help:
	@sed -n '/^# The targets, from/,/^#   APT_FLAGS/s/^# \{0,1\}//p' $(firstword $(MAKEFILE_LIST))

# $(call FETCH,URL,FILE): a recipe's lines that fetch URL into FILE with
# curl, through a part file beside it that is moved into place only when
# its SHA-256 is FILE's line in SHA256SUMS; a FILE without a line there is
# refused before anything is fetched.
define FETCH
	@grep -q '  $(2)$$' SHA256SUMS || { echo "$(2): no line in SHA256SUMS" >&2; exit 1; }
	@mkdir -p $(dir $(2))
	@curl -fsSL --retry 3 -o $(2).part $(1) && \
	    grep '  $(2)$$' SHA256SUMS | sed 's|  $(2)$$|  $(2).part|' | $(SHA256) -c - >/dev/null && \
	    mv $(2).part $(2) || { rm -f $(2).part; echo "$(1): not the file SHA256SUMS names" >&2; exit 1; }
endef

# podman and what it needs, each installed only when it is missing. On
# Linux: podman, uidmap for its rootless user namespaces, curl for the
# downloads and git for the version. On macOS: podman from Homebrew, and
# the Linux machine it runs its containers in.
depend:
ifeq ($(OS),Darwin)
	@command -v brew >/dev/null || { echo "make depend needs Homebrew (https://brew.sh)" >&2; exit 1; }
	@command -v podman >/dev/null || brew install podman
	@podman machine inspect >/dev/null 2>&1 || podman machine init
	@podman machine inspect --format '{{.State}}' | grep -qx running || podman machine start
else
	@command -v dpkg-query >/dev/null || { echo "make depend needs apt: install $(DEPEND_PACKAGES) by hand" >&2; exit 1; }
	@missing=; for p in $(DEPEND_PACKAGES); do \
	    dpkg-query -W -f='$${Status}\n' $$p 2>/dev/null | grep -q 'ok installed' || missing="$$missing $$p"; done; \
	    if [ -n "$$missing" ]; then sudo apt-get install --no-install-recommends $(APT_FLAGS) $$missing; \
	    else echo "$(DEPEND_PACKAGES) are installed" >&2; fi
endif

# The tag and the architecture, refused before podman runs when either is
# unknown.
check-version:
	@[ -n "$(VERSION)" ] || { echo "no version: the checkout has no commit for git describe" >&2; exit 1; }

check-arch:
	@[ -n "$(ARM_HOST_$(ARCH))" ] || { echo "ARCH=$(ARCH): one of $(ARCHS)" >&2; exit 1; }

# Each download fetched when it is missing, then every file SHA256SUMS
# names that is here checked in one go, so that a file changed in the
# cache stops the build.
sources: check-arch $(SOURCES)
	$(SHA256) -c --ignore-missing SHA256SUMS

$(BUILDROOT_TARBALL):
	$(call FETCH,$(BUILDROOT_URL),$@)

$(HEADERS_TARBALL):
	$(call FETCH,$(HEADERS_URL),$@)

$(ARM_TARBALL):
	$(call FETCH,$(ARM_SITE)/binrel/$(ARM_NAME),$@)

$(ARM_SRC_TARBALL):
	$(call FETCH,$(ARM_SITE)/srcrel/$(notdir $@),$@)

image: check-version check-arch sources
	podman build $(BUILD_ARGS) --tag $(TAG) --file Containerfile .

shell: check-version check-arch
	podman run --rm -it --network host --userns=keep-id --volume $(CURDIR):$(CURDIR) --workdir $(CURDIR) $(TAG) bash

# A version is pushed once, from its tag: the checkout at a tag and clean,
# and no image of that name in the registry yet, so that one version is
# one image.
check-release:
	@[ "$$(git describe --tags --exact-match 2>/dev/null | sed 's/^v//')" = '$(VERSION)' ] && git diff --quiet HEAD || \
	    { echo "$(VERSION): not the clean checkout of its tag: an image is pushed from its tag alone" >&2; exit 1; }

push: check-version check-arch check-release
	@! podman search --list-tags --limit 10000 --format '{{.Tag}}' $(IMAGE) | grep -qx '$(VERSION)-$(ARCH)' || \
	    { echo "$(TAG) is in the registry already: a version is pushed once" >&2; exit 1; }
	podman push $(TAG)

# The name of every architecture's image: a manifest list of the images
# make push sent, one per architecture, made again from the registry.
manifest: check-version check-release
	@! podman search --list-tags --limit 10000 --format '{{.Tag}}' $(IMAGE) | grep -qx '$(VERSION)' || \
	    { echo "$(IMAGE):$(VERSION) is in the registry already: a version is pushed once" >&2; exit 1; }
	-@podman manifest rm $(IMAGE):$(VERSION) >/dev/null 2>&1
	podman manifest create $(IMAGE):$(VERSION) $(foreach a,$(ARCHS),docker://$(IMAGE):$(VERSION)-$(a))
	podman manifest push --all $(IMAGE):$(VERSION) docker://$(IMAGE):$(VERSION)

# What the GPL asks to go with the image, for ARCH, in
# build/legal-info/ARCH: Buildroot's legal-info of the toolchain's
# configuration (the sources and licences of gcc, binutils, musl, the Linux
# headers and Go), made in a container of the image from the cache's
# downloads; Arm's source snapshot of its toolchain; and the list of the
# image's Ubuntu packages with their versions, whose sources Ubuntu's
# archive holds.
LEGAL_OUT = build/legal-info/$(ARCH)

legal-info: check-version check-arch sources $(ARM_SRC_TARBALL)
	rm -rf $(LEGAL_OUT) && mkdir -p $(LEGAL_OUT)/arm
	podman run --rm --network host --userns=keep-id --volume $(abspath cache):/cache \
	    --volume $(CURDIR)/configs:/builder/configs:ro --volume $(abspath $(LEGAL_OUT)):/legal-info \
	    $(TAG) sh -c 'set -e; tar -xJf /cache/buildroot-$(BUILDROOT_VERSION).tar.xz -C /tmp; \
	        make -C /tmp/buildroot-$(BUILDROOT_VERSION) O=/tmp/out \
	            BR2_DEFCONFIG=/builder/configs/toolchain_defconfig defconfig; \
	        BR2_DL_DIR=/cache/dl make -C /tmp/out legal-info; \
	        cp -a /tmp/out/legal-info /legal-info/buildroot'
	cp $(ARM_SRC_TARBALL) $(LEGAL_OUT)/arm/
	podman run --rm --network none $(TAG) dpkg-query -W -f='$${Package} $${Version}\n' > $(LEGAL_OUT)/ubuntu-packages.txt

clean:
	rm -rf build
