#!/bin/sh
#
# check-runtime.sh: fails on a program in a tree that lacks a library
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

# check-runtime.sh DIR...: every dynamically linked ELF program and shared
# library of this machine's architecture below each DIR is given to ldd,
# and the script fails, naming each, on one that needs a library the
# system does not have. Files of another architecture (a target's sysroot)
# and statically linked programs (Go's) are passed over.

set -eu

# The words file(1) gives this machine's ELF files.
case $(uname -m) in
    x86_64)  MACHINE='x86-64' ;;
    aarch64) MACHINE='ARM aarch64' ;;
    *)       echo "check-runtime.sh: unknown machine $(uname -m)" >&2; exit 1 ;;
esac

# Each dynamically linked file of this machine, and what ldd cannot find
# for it.
missing=$(for dir in "$@"; do
    find "$dir" -type f | while IFS= read -r path; do
        case $(file -b "$path") in
            ELF*relocatable*) ;;
            ELF*"$MACHINE"*dynamically*)
                ldd "$path" 2>/dev/null | grep 'not found' | sed "s|^|$path: |" || true ;;
        esac
    done
done)
if [ -n "$missing" ]; then
    printf '%s\n' "$missing" >&2
    echo "check-runtime.sh: libraries missing" >&2
    exit 1
fi
