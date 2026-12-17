/* SPDX-License-Identifier: GPL-2.0 */
/* force-included: the helper sources bundled into simpledrm.ko must not export (or re-export) anything */
#ifndef TB330FU_NOEXPORT_H
#define TB330FU_NOEXPORT_H
#include <linux/export.h>
#undef EXPORT_SYMBOL
#undef EXPORT_SYMBOL_GPL
#undef EXPORT_SYMBOL_NS
#undef EXPORT_SYMBOL_NS_GPL
#define EXPORT_SYMBOL(x)
#define EXPORT_SYMBOL_GPL(x)
#define EXPORT_SYMBOL_NS(x, ns)
#define EXPORT_SYMBOL_NS_GPL(x, ns)
#endif
#undef CONFIG_RFKILL
#undef CONFIG_RFKILL_MODULE
#undef CONFIG_RFKILL_LEDS
#undef CONFIG_BT_HCIUART_BCSP
#undef CONFIG_BT_HCIUART_LL
#undef CONFIG_BT_HCIUART_ATH3K
#undef CONFIG_BT_HCIUART_3WIRE
#undef CONFIG_BT_HCIUART_INTEL
#undef CONFIG_BT_HCIUART_BCM
#undef CONFIG_BT_HCIUART_QCA
#undef CONFIG_BT_HCIUART_AG6XX
#undef CONFIG_BT_HCIUART_MRVL
#undef CONFIG_BT_HCIUART_SERDEV
#undef CONFIG_USER_NS
