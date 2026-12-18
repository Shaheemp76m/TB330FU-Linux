// SPDX-License-Identifier: GPL-2.0
/*
 * tb330fu_ppmtemp - answers the CPU temperature callbacks of mtk_ppm_v3.ko.
 *
 * Without these callbacks, mtk_ppm_v3 logs "ppm_get_cpu_temp, ... not init!"
 * ~20 times/sec because thermal_monitor.ko (which pulls in vendor GPU DVFS)
 * is not loaded.
 */
#include <linux/module.h>
#include <linux/moduleparam.h>

extern void mt_ppm_thermal_get_cpu_cluster_temp_cb(int (*cb_l)(void), int (*cb_b)(void));

static int cpu_temp_mc = 45000;
module_param(cpu_temp_mc, int, 0644);
MODULE_PARM_DESC(cpu_temp_mc, "CPU temperature in milli-degrees Celsius reported to mtk_ppm_v3");

static int tb330fu_temp_l(void)
{
	return READ_ONCE(cpu_temp_mc);
}

static int tb330fu_temp_b(void)
{
	return READ_ONCE(cpu_temp_mc);
}

static int __init ppmtemp_init(void)
{
	mt_ppm_thermal_get_cpu_cluster_temp_cb(tb330fu_temp_l, tb330fu_temp_b);
	pr_info("tb330fu_ppmtemp: registered PPM cluster temp callbacks (cpu_temp_mc=%d)\n", cpu_temp_mc);
	return 0;
}

static void __exit ppmtemp_exit(void)
{
	mt_ppm_thermal_get_cpu_cluster_temp_cb(NULL, NULL);
}

module_init(ppmtemp_init);
module_exit(ppmtemp_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("TB330FU: CPU temperature callbacks for mtk_ppm_v3");
