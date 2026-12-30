import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { expect, test } from "@playwright/test";
import { PlaywrightAgent } from "@midscene/web/playwright";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, "..");
const DOCS = path.join(ROOT, "docs");
const ENGINE = path.join(DOCS, "engine", "moongame.js");
const CACHE_DIR = path.join(HERE, "cache");
const ORIGIN = "http://moonstack.local";
const ARCADES = ["brick", "starfold", "rabbithop", "marionette"];

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".svg": "image/svg+xml",
  ".json": "application/json; charset=utf-8",
  ".txt": "text/plain; charset=utf-8",
  ".wasm": "application/wasm",
  ".png": "image/png",
};

function ensureEngine() {
  if (fs.existsSync(ENGINE) && fs.statSync(ENGINE).size > 0) return;
  execFileSync("moon", ["build", "--target", "js", "--release", "src/examples/browser"], {
    cwd: ROOT,
    stdio: "inherit",
  });
  fs.mkdirSync(path.dirname(ENGINE), { recursive: true });
  fs.copyFileSync(
    path.join(ROOT, "_build", "js", "release", "build", "examples", "browser", "browser.js"),
    ENGINE
  );
}

function attachErrorCollector(page) {
  const errors = [];
  page.on("pageerror", (e) => errors.push(`pageerror: ${e.message}`));
  page.on("console", (m) => {
    if (m.type() === "error") errors.push(`console.error: ${m.text()}`);
  });
  return errors;
}

async function mountStaticDocs(page) {
  await page.route(`${ORIGIN}/**`, async (route) => {
    const u = new URL(route.request().url());
    let rel = decodeURIComponent(u.pathname);
    if (rel === "/") rel = "/index.html";
    const full = path.resolve(DOCS, "." + rel);
    if (!full.startsWith(DOCS) || !fs.existsSync(full) || fs.statSync(full).isDirectory()) {
      await route.fulfill({ status: 404, body: "Not found" });
      return;
    }
    const ext = path.extname(full).toLowerCase();
    await route.fulfill({
      status: 200,
      contentType: MIME[ext] || "application/octet-stream",
      body: fs.readFileSync(full),
    });
  });
}

function hasModelKey() {
  return Boolean(process.env.MIDSCENE_MODEL_API_KEY && process.env.MIDSCENE_MODEL_API_KEY.trim());
}

async function toggleSettingsDrawer(page) {
  const toggle = page.locator("#settings-toggle");
  const drawer = page.locator("#settings-drawer");
  const close = page.locator("#drawer-close");

  await expect(toggle).toBeVisible();
  await toggle.click();
  await expect(drawer).toHaveAttribute("aria-hidden", "false");
  await expect(drawer).toHaveClass(/is-open/);
  await close.click();
  await expect(drawer).toHaveAttribute("aria-hidden", "true");
}

test("homepage renders all four paper arcades and toggles drawer panel cleanly", async ({ page }) => {
  ensureEngine();
  await mountStaticDocs(page);
  const errors = attachErrorCollector(page);

  await page.goto(`${ORIGIN}/index.html`);
  await page.waitForLoadState("networkidle");
  await page.waitForTimeout(400);

  for (const id of ARCADES) {
    const consoleCard = page.locator(`[data-console="${id}"]`);
    await expect(consoleCard).toBeVisible();
    await consoleCard.scrollIntoViewIfNeeded();
    await expect(consoleCard.locator("[data-console-view] svg").first()).toBeVisible();
    const reloadBtn = consoleCard.locator('[data-console-action="reload"]');
    if (await reloadBtn.count()) {
      await reloadBtn.click();
    } else {
      await consoleCard.click();
    }
    await page.keyboard.press("ArrowRight");
    await page.waitForTimeout(100);
  }

  await toggleSettingsDrawer(page);
  expect(errors).toEqual([]);
});

test("showcase switches all four cartridges, toggles panels, and runs AI checks when key is set", async ({ page }) => {
  ensureEngine();
  fs.mkdirSync(CACHE_DIR, { recursive: true });
  await mountStaticDocs(page);
  const errors = attachErrorCollector(page);

  await page.goto(`${ORIGIN}/showcase.html`);
  await page.waitForLoadState("networkidle");
  await page.waitForTimeout(500);

  for (const id of ARCADES) {
    const btn = page.locator(`[data-pick-console="${id}"]`);
    await expect(btn).toBeVisible();
    await btn.click();
    await expect(btn).toHaveClass(/is-active/);
    await page.waitForTimeout(150);
    await expect(page.locator("[data-live-view] svg").first()).toBeVisible();
  }

  await page.locator('[data-pick-console="brick"]').click();
  await page.locator('[data-backend-tab="record"]').click();
  await expect(page.locator('[data-backend-tab="record"]')).toHaveAttribute("aria-selected", "true");
  await page.locator('[data-backend-tab="tty"]').click();
  await expect(page.locator('[data-backend-tab="tty"]')).toHaveAttribute("aria-selected", "true");

  if (hasModelKey()) {
    const agent = new PlaywrightAgent(page, {
      cache: {
        id: "moongame-site",
        cacheDir: CACHE_DIR,
        strategy: "read-write",
      },
      generateReport: false,
      autoPrintReportMsg: false,
    });
    await agent.aiAct("Click the Reload & restart button inside the live game cabinet");
    await page.keyboard.press("ArrowRight");
    await page.keyboard.press("ArrowLeft");
    await page.waitForTimeout(300);
    await agent.aiAssert(
      "The page displays a cardboard-style moongame showcase with status readouts (such as TICK, SCORE, LIVES), Auto play and Reload controls, and a TTY/ANSI frame"
    );
  } else {
    const reload = page.locator('[data-action="reload"]');
    await expect(reload).toBeVisible();
    await reload.click();
    await page.keyboard.press("ArrowRight");
    await page.keyboard.press("ArrowRight");
    await page.keyboard.press("ArrowLeft");
    await page.waitForTimeout(250);
    await expect(page.getByText(/Brick Theatre/i).first()).toBeVisible();
  }

  await toggleSettingsDrawer(page);
  expect(errors).toEqual([]);
});

test("390px viewport has zero horizontal overflow across site pages and editor API docs", async ({ page }) => {
  ensureEngine();
  await mountStaticDocs(page);
  const errors = attachErrorCollector(page);

  await page.setViewportSize({ width: 390, height: 844 });
  for (const route of ["/index.html", "/showcase.html", "/guide.html", "/api.html#pkg-editor"]) {
    await page.goto(`${ORIGIN}${route}`);
    await page.waitForLoadState("networkidle");
    await page.waitForTimeout(200);

    const overflow = await page.evaluate(() => ({
      scrollWidth: document.documentElement.scrollWidth,
      innerWidth: window.innerWidth,
    }));
    expect(
      overflow.scrollWidth,
      `${route} overflowed horizontally: ${overflow.scrollWidth} > ${overflow.innerWidth}`
    ).toBeLessThanOrEqual(overflow.innerWidth);
  }

  await expect(page.locator("#pkg-editor")).toBeVisible();
  expect(errors).toEqual([]);
});
