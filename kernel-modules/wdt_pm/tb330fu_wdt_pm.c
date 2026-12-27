// SPDX-License-Identifier: GPL-2.0-only
/*
 * tb330fu_wdt_pm - Suspend/resume PM wrapper for MediaTek MT6768 TOPRGU watchdog.
 *
 * The stock vendor mtk_wdt.ko in vendor_boot omits .pm suspend/resume callbacks,
 * leaving 10007000.toprgu running (31s timeout) after suspend freezes the
 * watchdog kicker thread ([wdtk]). Registering syscore_ops pauses TOPRGU right
 * before entering sleep and reloads/re-enables it immediately upon wakeup.
 */
#include <linux/io.h>
#include <linux/module.h>
#include <linux/syscore_ops.h>

#define TOPRGU_BASE		0x10007000UL
#define TOPRGU_SIZE		0x1000UL

#define WDT_MODE		0x00
#define WDT_MODE_EN		BIT(0)
#define WDT_MODE_KEY		0x22000000U

#define WDT_RST			0x08
#define WDT_RST_RELOAD		0x1971U

static void __iomem *wdt_base;
static bool wdt_was_enabled;

static int tb330fu_wdt_syscore_suspend(void)
{
	u32 reg;

	if (!wdt_base)
		return 0;

	reg = readl(wdt_base + WDT_MODE);
	wdt_was_enabled = (reg & WDT_MODE_EN) != 0;
	if (wdt_was_enabled) {
		reg = (reg & ~WDT_MODE_EN) | WDT_MODE_KEY;
		writel(reg, wdt_base + WDT_MODE);
	}
	return 0;
}

static void tb330fu_wdt_syscore_resume(void)
{
	u32 reg;

	if (!wdt_base || !wdt_was_enabled)
		return;

	writel(WDT_RST_RELOAD, wdt_base + WDT_RST);
	reg = readl(wdt_base + WDT_MODE);
	reg |= WDT_MODE_EN | WDT_MODE_KEY;
	writel(reg, wdt_base + WDT_MODE);
	writel(WDT_RST_RELOAD, wdt_base + WDT_RST);
	wdt_was_enabled = false;
}

static struct syscore_ops tb330fu_wdt_syscore_ops = {
	.suspend = tb330fu_wdt_syscore_suspend,
	.resume = tb330fu_wdt_syscore_resume,
};

static int __init tb330fu_wdt_pm_init(void)
{
	wdt_base = ioremap(TOPRGU_BASE, TOPRGU_SIZE);
	if (!wdt_base) {
		pr_err("tb330fu_wdt_pm: failed to ioremap 0x%lx\n", TOPRGU_BASE);
		return -ENOMEM;
	}
	register_syscore_ops(&tb330fu_wdt_syscore_ops);
	pr_info("tb330fu_wdt_pm: registered TOPRGU syscore suspend/resume\n");
	return 0;
}

static void __exit tb330fu_wdt_pm_exit(void)
{
	unregister_syscore_ops(&tb330fu_wdt_syscore_ops);
	if (wdt_base) {
		iounmap(wdt_base);
		wdt_base = NULL;
	}
	pr_info("tb330fu_wdt_pm: unregistered TOPRGU syscore suspend/resume\n");
}

module_init(tb330fu_wdt_pm_init);
module_exit(tb330fu_wdt_pm_exit);
MODULE_DESCRIPTION("Suspend/resume pause/restart for MT6768 TOPRGU watchdog");
MODULE_LICENSE("GPL");
