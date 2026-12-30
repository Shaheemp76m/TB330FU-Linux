// SPDX-License-Identifier: GPL-2.0-only
/*
 * tb330fu_wdt_pm - Suspend/resume PM wrapper for MediaTek MT6768 TOPRGU watchdog.
 *
 * The stock vendor mtk_wdt.ko in vendor_boot omits .pm suspend/resume callbacks,
 * leaving 10007000.toprgu running (31s timeout) after suspend freezes the
 * watchdog kicker thread ([wdtk]). Because Linux s2idle does not invoke
 * syscore_ops, we register a PM notifier (PM_SUSPEND_PREPARE / PM_POST_SUSPEND)
 * so TOPRGU is paused before entering s2idle (or deep) sleep and reloaded /
 * re-enabled immediately upon wakeup.
 */
#include <linux/io.h>
#include <linux/module.h>
#include <linux/mutex.h>
#include <linux/notifier.h>
#include <linux/suspend.h>

#define TOPRGU_BASE		0x10007000UL
#define TOPRGU_SIZE		0x1000UL

#define WDT_MODE		0x00
#define WDT_MODE_EN		BIT(0)
#define WDT_MODE_KEY		0x22000000U

#define WDT_RST			0x08
#define WDT_RST_RELOAD		0x1971U

static void __iomem *wdt_base;
static bool wdt_was_enabled;
static DEFINE_MUTEX(wdt_pm_lock);

static void tb330fu_wdt_pause(void)
{
	u32 reg;

	mutex_lock(&wdt_pm_lock);
	if (wdt_base && !wdt_was_enabled) {
		reg = readl(wdt_base + WDT_MODE);
		wdt_was_enabled = (reg & WDT_MODE_EN) != 0;
		if (wdt_was_enabled) {
			reg = (reg & ~WDT_MODE_EN) | WDT_MODE_KEY;
			writel(reg, wdt_base + WDT_MODE);
		}
	}
	mutex_unlock(&wdt_pm_lock);
}

static void tb330fu_wdt_resume(void)
{
	u32 reg;

	mutex_lock(&wdt_pm_lock);
	if (wdt_base && wdt_was_enabled) {
		writel(WDT_RST_RELOAD, wdt_base + WDT_RST);
		reg = readl(wdt_base + WDT_MODE);
		reg |= WDT_MODE_EN | WDT_MODE_KEY;
		writel(reg, wdt_base + WDT_MODE);
		writel(WDT_RST_RELOAD, wdt_base + WDT_RST);
		wdt_was_enabled = false;
	}
	mutex_unlock(&wdt_pm_lock);
}

static int tb330fu_wdt_pm_notify(struct notifier_block *nb,
				 unsigned long mode, void *unused)
{
	switch (mode) {
	case PM_SUSPEND_PREPARE:
		tb330fu_wdt_pause();
		break;
	case PM_POST_SUSPEND:
		tb330fu_wdt_resume();
		break;
	default:
		break;
	}
	return NOTIFY_DONE;
}

static struct notifier_block tb330fu_wdt_pm_nb = {
	.notifier_call = tb330fu_wdt_pm_notify,
};

static int __init tb330fu_wdt_pm_init(void)
{
	int ret;

	wdt_base = ioremap(TOPRGU_BASE, TOPRGU_SIZE);
	if (!wdt_base) {
		pr_err("tb330fu_wdt_pm: failed to ioremap 0x%lx\n", TOPRGU_BASE);
		return -ENOMEM;
	}
	ret = register_pm_notifier(&tb330fu_wdt_pm_nb);
	if (ret) {
		iounmap(wdt_base);
		wdt_base = NULL;
		return ret;
	}
	pr_info("tb330fu_wdt_pm: registered TOPRGU PM notifier\n");
	return 0;
}

static void __exit tb330fu_wdt_pm_exit(void)
{
	unregister_pm_notifier(&tb330fu_wdt_pm_nb);
	tb330fu_wdt_resume();
	if (wdt_base) {
		iounmap(wdt_base);
		wdt_base = NULL;
	}
	pr_info("tb330fu_wdt_pm: unregistered TOPRGU PM notifier\n");
}

module_init(tb330fu_wdt_pm_init);
module_exit(tb330fu_wdt_pm_exit);
MODULE_DESCRIPTION("Suspend/resume pause/restart for MT6768 TOPRGU watchdog");
MODULE_LICENSE("GPL");
