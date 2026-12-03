# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
"""Print LOCK's Terraform URL and sha256 for PLATFORM, space-separated."""

import sys
import tomllib

lock, platform = sys.argv[1:]
with open(lock, "rb") as f:
    tools = tomllib.load(f).get("tools", {})
try:
    entry = tools["terraform"][0][f"platforms.{platform}"]
    url, checksum = entry["url"], entry["checksum"]
except (KeyError, IndexError):
    sys.exit(f"no terraform {platform} entry in {lock}")
algorithm, _, digest = checksum.partition(":")
if algorithm != "sha256":
    sys.exit(f"terraform {platform} checksum in {lock} is not sha256")
print(url, digest)
