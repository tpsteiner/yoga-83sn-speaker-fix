# SPDX-License-Identifier: GPL-2.0-only
# Out-of-tree rebuild of soundwire-intel with an 83SN phantom-RT722 DMI quirk.
# Sources are vendored from Linux 7.1.8 drivers/soundwire/. Only dmi-quirks.c is
# modified (one adr_remap entry); every other file is upstream-pristine.

obj-m += soundwire-intel.o

soundwire-intel-y := \
	intel.o \
	intel_ace2x.o \
	intel_ace2x_debugfs.o \
	intel_auxdevice.o \
	intel_init.o \
	dmi-quirks.o \
	intel_bus_common.o
