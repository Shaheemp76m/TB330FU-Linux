# SPDX-License-Identifier: GPL-2.0
obj-m += bluetooth.o

bluetooth-y := af_bluetooth.o hci_core.o hci_conn.o hci_event.o mgmt.o \
	hci_sock.o hci_sysfs.o l2cap_core.o l2cap_sock.o smp.o lib.o \
	ecdh_helper.o hci_request.o mgmt_util.o mgmt_config.o hci_codec.o \
	eir.o hci_sync.o sco.o iso.o hci_debugfs.o coredump.o \
	hci_ldisc.o hci_h4.o

ccflags-y := -include $(src)/noexport.h -DCONFIG_BT_HCIUART_H4=1
