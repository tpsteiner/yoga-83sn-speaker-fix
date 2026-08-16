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
The same crash is reported on the ASUS UX8407AA (thesofproject/linux#5837),
so the kernel part may help other machines. The UCM part is specific to the
RT721 + RT1320 codec pair.

## The issue

The firmware declares two Realtek jack codecs on SoundWire link 3: RT721
(real) and RT722 (phantom). Only RT721 attaches. RT722 stays `UNATTACHED`
because the silicon is absent. The kernel still builds a jack DAI link for the
phantom. Two DAI links then carry the same name `SDW3-Playback-SimpleJack`.
The duplicate name fails card registration with `-EEXIST`. The `sof_sdw`
probe fails with `-12`. No SOF audio card registers. The speakers ride the
RT1320 amp on that missing card, so they go silent. HDMI audio is unaffected.

A second gap follows once the card registers: ALSA UCM ships no
`codecs/rt721+rt1320/init.conf`, so audio still does not reach the speaker
amp.

## The fix

Two parts:

- Kernel module. Rebuild `snd-soc-sdw-utils` with a one-function patch. The
  patch adds `is_peripheral_attached()` to `asoc_sdw_parse_sdw_endpoints()`
  and skips the endpoints of an `UNATTACHED` peripheral. The phantom jack DAI
  is never built, so the name collision disappears. The patch adapts Sergey
  Lebedev's unmerged upstream patch (see Credit). Delivery is a DKMS package.
  It rebuilds the module from kernel sources vendored under `dkms/` and
  overrides the in-tree module on the stock kernel. It rebuilds on every
  kernel bump.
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
cat /proc/asound/cards         # a sof-soundwire card appears
speaker-test -Dpulse -c2 -l1   # sound from the speakers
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
2. Copy `sound/soc/sdw_utils/*.c` and `soc_sdw_rt_amp_coeff_tables.h` into
   `dkms/sdw_utils/`, and `sound/soc/codecs/rt1308.h` into `dkms/codecs/`.
3. Reconcile `dkms/Makefile`: its object list must match the new kernel's
   `sound/soc/sdw_utils/Makefile`. A bump can add, drop, or rename a file.
4. Apply the patch from the repo root. It may need hand-application if the
   upstream context drifted:
   ```
   patch -p4 -d dkms/sdw_utils < patch/soc_sdw_utils-skip-unattached-soundwire-ghost.patch
   ```
5. Re-add the change-notice comment at the top of `dkms/sdw_utils/soc_sdw_utils.c`.
   The fresh copy drops it.
6. Set `PACKAGE_VERSION` in `dkms/dkms.conf` to the new kernel version.
7. Run `sudo ./install.sh`.

## When upstream fixes it

Drop this fix once the kernel and ALSA ship their own. This package rebuilds the
frozen module on every kernel, so it shadows the in-tree module until you remove
it. Recheck after a major kernel bump.

Kernel side. Watch for a status or `UNATTACHED` filter in
`asoc_sdw_parse_sdw_endpoints()` (`sound/soc/sdw_utils/soc_sdw_utils.c`), or an
`83SN` entry in `drivers/soundwire/dmi-quirks.c`, in your kernel tree. To
confirm on the machine: run `sudo ./uninstall.sh`, reboot the new stock
kernel, then `cat /proc/asound/cards`. A `sof-soundwire` card without this
module means the kernel fix landed. Leave the module removed. If the card is
gone, reinstall with `sudo ./install.sh`.

UCM side. When `alsa-ucm-conf` ships `codecs/rt721+rt1320/init.conf`, its
package install conflicts with our file (Arch `pacman` reports a file-exists
error). Remove our drop-in and take the packaged version:

```
sudo rm /usr/share/alsa/ucm2/codecs/rt721+rt1320/init.conf
```

## Credit

- Kernel patch adapts Sergey Lebedev's "[PATCH 2/3] ASoC: sdw_utils: skip
  endpoints of a peripheral that is not on the bus"
  (patchwork.kernel.org, message id `20260804225853.31585-3-lsa.uz@pm.me`).
  Unmerged at time of writing.
- Vendored sources under `dkms/` are from the Linux kernel, GPL-2.0-only.
- Upstream crash report: thesofproject/linux#5837.

## License

GPL-2.0-only. See `LICENSE`.
