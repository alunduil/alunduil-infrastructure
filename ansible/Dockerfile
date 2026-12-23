# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# CI's stand-in for the NanoPi-NEO3: its Debian point release, plus what the
# box has that Ansible's modules and sudo need.
FROM debian:12.15@sha256:b67460dbc208490b4a9bc304fbf64bdbba683ac535343686e2fe5639eeffd9e6
RUN apt-get update \
  && apt-get install --yes --no-install-recommends \
    ca-certificates python3 python3-apt sudo systemd
CMD ["sleep", "infinity"]
