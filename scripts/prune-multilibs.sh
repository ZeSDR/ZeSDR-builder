#!/bin/sh
#
# prune-multilibs.sh: cuts arm-none-eabi's libraries to one multilib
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

# prune-multilibs.sh TOOLCHAIN FLAG...: in Arm's arm-none-eabi toolchain
# unpacked at TOOLCHAIN, every multilib's libraries are deleted but those
# the compiler takes for FLAG... (the loader's -mcpu, -marm and
# -mfloat-abi). The default multilib, at the top of each directory, loses
# its libraries and start files alone; the specs and linker scripts there
# stay, as every multilib finds them. A program is then compiled and
# linked with FLAG..., so that a toolchain cut too far stops the script.

set -eu

TOOLCHAIN=$1
shift
GCC=$TOOLCHAIN/bin/arm-none-eabi-gcc

# The multilib FLAG... selects, and the directories that hold a multilib's
# files: newlib's, libgcc's and the C++ library's headers, where they are
# still there.
KEEP=$("$GCC" "$@" -print-multi-directory)
LIBGCC=$(dirname "$("$GCC" -print-libgcc-file-name)")
CXXBITS=$(find "$TOOLCHAIN/arm-none-eabi/include/c++" -mindepth 2 -maxdepth 2 -type d -name arm-none-eabi 2>/dev/null || true)
BASES="$TOOLCHAIN/arm-none-eabi/lib $LIBGCC $CXXBITS"
echo "prune-multilibs.sh: keeping multilib $KEEP" >&2

# Every other multilib goes. One whose directory holds the kept one's loses
# its own files alone, not the directories below them; the default one
# its archives and objects alone.
"$GCC" -print-multi-lib | while IFS=';' read -r dir flags; do
    [ "$dir" = "$KEEP" ] && continue
    if [ "$dir" = . ]; then
        for base in $BASES; do
            [ -d "$base" ] && find "$base" -maxdepth 1 -type f \( -name '*.a' -o -name '*.o' \) -delete
        done
        continue
    fi
    for base in $BASES; do
        [ -d "$base/$dir" ] || continue
        case "$KEEP/" in
            "$dir"/*) find "$base/$dir" -maxdepth 1 -type f -exec rm -f {} + ;;
            *)        rm -rf "${base:?}/$dir" ;;
        esac
    done
done

# What is left still compiles and links for FLAG...
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
printf 'int main(void) { return 0; }\n' > "$WORK/main.c"
"$GCC" "$@" --specs=nosys.specs -o "$WORK/main.elf" "$WORK/main.c"
