> # ⚠️ WARNING: BUILT ENTIRELY BY AI
>
> Every part of this repository - the kernel patch, the vendored module, the
> DKMS packaging, the UCM drop-in, the shell scripts, and this README - was
> written by an AI agent. A human ran it and confirmed the speakers work, but
> you should read and understand it yourself before you build it into your
> kernel or run the scripts as root. Provided as-is, no warranty.

# yoga-83sn-speaker-fix

Temporary Linux fix for dead speakers on the Lenovo Yoga Pro 7i 15IPH11
(DMI product `83SN`, 2026, Panther Lake).

Verified on CachyOS (Arch), kernel 7.1.8, Realtek codecs RT721 + RT1320.

The kernel part matches DMI product `83SN` only. Another machine with the same
crash (for example the ASUS UX8407AA,
[thesofproject/linux#5837](https://github.com/thesofproject/linux/issues/5837))
needs its own DMI entry, or the generic filter variant at tag `filter-approach`
(see Alternative). The UCM part is specific to the RT721 + RT1320 codec pair.

## The issue

The firmware declares two Realtek jack codecs on SoundWire link 3: RT721
(real) and RT722 (phantom). Only RT721 attaches. RT722 stays `UNATTACHED`
because the silicon is absent. The kernel still builds a jack DAI link for the
phantom `_ADR`. Two DAI links then carry the same name
`SDW3-Playback-SimpleJack`. The duplicate name fails card registration with
`-EEXIST`. The `sof_sdw` probe fails with `-12`. No SOF audio card registers.
The speakers ride the RT1320 amp on that missing card, so they go silent. HDMI
audio is unaffected.

A second gap follows once the card registers: ALSA UCM ships no
`codecs/rt721+rt1320/init.conf`, so audio still does not reach the speaker
amp.

## The fix

Two parts:

- Kernel module. Rebuild `soundwire-intel` with a one-entry DMI quirk. The
  patch adds an `adr_remap` entry to `dmi-quirks.c` that matches DMI product
  `83SN` and remaps the phantom RT722 `_ADR` (`0x000330025d072201`) to `0`.
  The existing `find_slave()` treats a zero address as absent, so the ghost is
  dropped before a Slave device is created. It never enters the `sof_sdw`
  peripheral list, so the duplicate DAI is never built and the name collision
  disappears. This is the per-machine DMI-quirk mechanism the SOF/SoundWire
  maintainers prefer. Delivery is a DKMS package. It rebuilds the module from
  kernel sources vendored under `dkms/` and overrides the in-tree module on
  the stock kernel. It rebuilds on every kernel bump.
- UCM drop-in. Add `/usr/share/alsa/ucm2/codecs/rt721+rt1320/init.conf`. It
  includes the RT1320 amp init, so pipewire exposes a real speaker sink.

## Install

Prerequisites: `dkms` and the kernel headers for your running kernel. A
clang-built kernel (CachyOS and similar) also needs the `clang`, `llvm`, and
`lld` packages, because the module must build with the kernel's compiler.

```
sudo ./install.sh
```

Reboot. Then verify:

```
cat /proc/asound/cards               # a sof-soundwire card appears
ls /sys/bus/soundwire/devices        # no sdw:0:3:025d:0722:01 (phantom gone)
speaker-test -Dpulse -c2 -l1         # sound from the speakers
```

## Remove

```
sudo ./uninstall.sh
```

Reboot to return to the stock module.

## New kernel

DKMS rebuilds the module on each kernel update. The vendored sources are frozen
at `PACKAGE_VERSION`. A kernel that changes the module API fails the build
loudly. A kernel that does not still builds, and shadows the in-tree module (see
"When upstream fixes it"). Re-vendor on an API break:

1. Get the kernel source that matches your running kernel version.
2. Copy these files from `drivers/soundwire/` into `dkms/` (flat):
   `intel.c`, `intel_ace2x.c`, `intel_ace2x_debugfs.c`, `intel_auxdevice.c`,
   `intel_init.c`, `dmi-quirks.c`, `intel_bus_common.c`, and the headers
   `bus.h`, `cadence_master.h`, `intel.h`, `intel_auxdevice.h`.
3. Reconcile `dkms/Makefile`: its `soundwire-intel-y` object list must match
   the new kernel's `drivers/soundwire/Makefile`. A bump can add, drop, or
   rename a file.
4. Apply the patch from the repo root. It may need hand-application if the
   upstream context drifted:
   ```
   patch -p3 -d dkms < patch/dmi-quirks-83sn-drop-phantom-rt722.patch
   ```
5. Set `PACKAGE_VERSION` in `dkms/dkms.conf` to the new kernel version.
6. Run `sudo ./install.sh`.

## When upstream fixes it

Drop this fix once the kernel ships its own. This package rebuilds the frozen
module on every kernel, so it shadows the in-tree module until you remove it.
Recheck after a major kernel bump.

Kernel side. Watch mainline
[`drivers/soundwire/dmi-quirks.c`](https://github.com/torvalds/linux/blob/master/drivers/soundwire/dmi-quirks.c)
for a `LENOVO` product `83SN` entry (sibling Panther Lake Lenovo entries such
as `83QK` and `83SF` already live there), or any other `UNATTACHED`/phantom
handling that drops the RT722. The fix is usually developed first in the SOF
tree, so track the discussion at
[thesofproject/linux#5837](https://github.com/thesofproject/linux/issues/5837).
To confirm on the machine: run `sudo ./uninstall.sh`, reboot the new stock
kernel, then `cat /proc/asound/cards`. A `sof-soundwire` card without this
module means the kernel fix landed. Leave the module removed. If the card is
gone, reinstall with `sudo ./install.sh`.

UCM side. Watch the
[`alsa-ucm-conf` codecs directory](https://github.com/alsa-project/alsa-ucm-conf/tree/master/ucm2/codecs)
for a `rt721+rt1320` entry. It ships `rt721` and `rt1320` separately, but not
the combined path this machine's `spk:rt721+rt1320` component needs. When
`alsa-ucm-conf` ships `codecs/rt721+rt1320/init.conf`, its package install
conflicts with our file (Arch `pacman` reports a file-exists error). Remove our
drop-in and take the packaged version:

```
sudo rm /usr/share/alsa/ucm2/codecs/rt721+rt1320/init.conf
```

## Alternative: runtime filter

Tag `filter-approach` holds an earlier implementation. It overrides
`snd-soc-sdw-utils` with Sergey Lebedev's runtime filter, which skips the
endpoints of any `UNATTACHED` SoundWire peripheral. It is not tied to a DMI
id, so it fixes any machine with a phantom `UNATTACHED` endpoint, not just the
83SN. It vendors more files (the whole `sdw_utils` module) and is further from
eventual upstream. `main` uses the DMI quirk because it is smaller, 83SN-exact,
and the mechanism maintainers prefer.

`filter-approach` is a tag, not a branch. To build the filter variant from a
clone:

```
git checkout filter-approach   # detached HEAD is expected for a tag
sudo ./install.sh              # installs sdw-utils-83snfix + the UCM drop-in
```

Reboot. Return to the DMI quirk with `git checkout main`.

Switching an already-installed system between the two is not just a checkout.
Each variant ships a different DKMS package (`sdw-intel-83snfix` for the quirk,
`sdw-utils-83snfix` for the filter), and `install.sh` / `uninstall.sh` each
manage only their own package. Remove the current one before installing the
other, running each script from its matching checkout:

```
sudo ./uninstall.sh            # from the current checkout: removes its module + UCM
git checkout filter-approach   # the other variant (or: git checkout main)
sudo ./install.sh              # installs it + reinstates the UCM drop-in
```

Reboot after switching. Both variants share the same UCM drop-in, so
`uninstall.sh` removing it and `install.sh` re-adding it is expected.

## Credit

- DMI quirk entry for `drivers/soundwire/dmi-quirks.c`. The `adr_remap`
  mechanism and `find_slave()` zero-address drop are existing kernel infra;
  this adds one table entry.
- The `filter-approach` tag adapts Sergey Lebedev's "[PATCH 2/3] ASoC:
  sdw_utils: skip endpoints of a peripheral that is not on the bus"
  ([lore.kernel.org](https://lore.kernel.org/alsa-devel/20260804225853.31585-3-lsa.uz@pm.me/),
  message id `20260804225853.31585-3-lsa.uz@pm.me`). Unmerged at time of
  writing.
- Vendored sources under `dkms/` are from the Linux kernel, GPL-2.0-only.
- Upstream crash report:
  [thesofproject/linux#5837](https://github.com/thesofproject/linux/issues/5837).

## License

GPL-2.0-only. See `LICENSE`.
