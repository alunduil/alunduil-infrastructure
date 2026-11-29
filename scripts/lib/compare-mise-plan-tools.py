# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
"""Exit 0 when two mise configs or lockfiles match on everything plan uses.

Usage: python3 -I compare-mise-plan-tools.py <base> <head>

PLAN_TOOLS names the tools plan installs. A backend-qualified key such as
"aqua:hashicorp/terraform" can name one of them, so those keys count too.
"""

import os
import sys
import tomllib

plan_tools = os.environ["PLAN_TOOLS"].split()


def plan_view(path):
    with open(path, "rb") as f:
        config = tomllib.load(f)
    tools = config.get("tools", {})
    config["tools"] = {k: v for k, v in tools.items() if k in plan_tools or ":" in k}
    return config


sys.exit(plan_view(sys.argv[1]) != plan_view(sys.argv[2]))
