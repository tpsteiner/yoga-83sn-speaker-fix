# SPDX-License-Identifier: GPL-2.0-only
# Out-of-tree rebuild of snd-soc-sdw-utils with the 83SN phantom-codec fix.
# Sources are vendored from Linux 7.1.8 under sdw_utils/ and codecs/.
# soc_sdw_utils.c carries the patch; every other file is upstream-pristine.

obj-m += snd-soc-sdw-utils.o

snd-soc-sdw-utils-y := \
	sdw_utils/soc_sdw_utils.o \
	sdw_utils/soc_sdw_dmic.o \
	sdw_utils/soc_sdw_rt_dmic.o \
	sdw_utils/soc_sdw_rt700.o \
	sdw_utils/soc_sdw_rt711.o \
	sdw_utils/soc_sdw_rt5682.o \
	sdw_utils/soc_sdw_rt_sdca_jack_common.o \
	sdw_utils/soc_sdw_rt_amp.o \
	sdw_utils/soc_sdw_rt_mf_sdca.o \
	sdw_utils/soc_sdw_bridge_cs35l56.o \
	sdw_utils/soc_sdw_cs42l42.o \
	sdw_utils/soc_sdw_cs42l43.o \
	sdw_utils/soc_sdw_cs42l45.o \
	sdw_utils/soc_sdw_cs47l47.o \
	sdw_utils/soc_sdw_cs_amp.o \
	sdw_utils/soc_sdw_maxim.o \
	sdw_utils/soc_sdw_ti_amp.o
