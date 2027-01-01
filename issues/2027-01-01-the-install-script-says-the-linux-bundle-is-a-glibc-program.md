# `install.sh` says that the Linux bundle is a glibc program, and sends NixOS to `--from-source`

**Severity:** S3

**Found:** 2027-01-01, while the install page was compared with the script (v0.2.98).

## What happens

The Linux bundle that the script installs is the static musl one
(`yo-v0.2.98-x86_64-unknown-linux-musl`, `file` says "statically linked"). It needs
no loader and runs on NixOS and Alpine. Three places of `scripts/install.sh` say
something else:

1. `check_dynamic_loader` runs before the bundle is chosen. On a system without
   `/lib64/ld-linux-x86-64.so.2` (NixOS) it prints

   ```
   WARNING: this system has no /lib64/ld-linux-x86-64.so.2.
   The published bundle is a normal glibc binary and will fail to start
   ```

   and advises `steam-run`, `patchelf` and `--from-source`. Then the static bundle
   is installed and runs.
2. `--help` says "The source build works where no bundle can run - notably Alpine/musl
   and NixOS, whose loaders the prebuilt glibc binary cannot use."
3. `install_dist` takes a failed probe (`download_probe`) as "no such asset". With a
   network that dropped one request it printed "v0.2.98 predates the static musl
   bundles - using its glibc bundle." and then failed on an asset that no release since
   v0.2.12 has.

## Reproduction

Read: `scripts/install.sh`, `check_dynamic_loader` and its call in `main_install`.
For 3, let the `HEAD` request of `download_probe` fail once (a proxy that refuses it).

## Root cause

The texts are from the time of the glibc bundles. The script still asks for them as a
fallback, for releases older than v0.2.7 (x86_64) and v0.2.12 (aarch64).

## Repair

Ask for the loader only after `install_dist` has chosen the glibc bundle; say in
`--help` that `--from-source` is for a compiler or flags of one's own; and tell a probe
that got no answer from a probe that got 404: the first is a network error and stops
the install with that text.
