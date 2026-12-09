#!/bin/sh
#
# strip-host.sh: strips the programs and libraries of this machine in a tree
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

# strip-host.sh DIR...: every ELF executable and shared library of this
# machine's architecture below each DIR is stripped of what it does not
# need to run (strip --strip-unneeded). ELF files of another architecture,
# a target's sysroot and its objects, are left as they are, and so are
# relocatable objects, which a compiler links. A strip that fails stops the
# script.

set -eu

# The words file(1) gives this machine's ELF files.
case $(uname -m) in
    x86_64)  MACHINE='x86-64' ;;
    aarch64) MACHINE='ARM aarch64' ;;
    *)       echo "strip-host.sh: unknown machine $(uname -m)" >&2; exit 1 ;;
esac

# Each regular file, by what file(1) says it is.
for dir in "$@"; do
    find "$dir" -type f | while IFS= read -r path; do
        case $(file -b "$path") in
            ELF*relocatable*) ;;
            ELF*"$MACHINE"*)
                strip --strip-unneeded "$path" ||
                    { echo "strip-host.sh: $path not stripped" >&2; exit 1; } ;;
        esac
    done
done
