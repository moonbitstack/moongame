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

test("black-box player selects arcade cartridge and drives game with keyboard", async ({ page }) => {
  ensureEngine();
  fs.mkdirSync(CACHE_DIR, { recursive: true });
  await mountStaticDocs(page);

  const errors = [];
  page.on("pageerror", (e) => errors.push(`pageerror: ${e.message}`));
  page.on("console", (m) => {
    if (m.type() === "error") errors.push(`console.error: ${m.text()}`);
  });

  await page.goto(`${ORIGIN}/showcase.html`);
  await page.waitForLoadState("networkidle");
  await page.waitForTimeout(500);

  const hasKey = Boolean(process.env.MIDSCENE_MODEL_API_KEY);
  const agent = new PlaywrightAgent(page, {
    cache: {
      id: "moongame-site",
      cacheDir: CACHE_DIR,
      strategy: hasKey ? "read-write" : "read-only",
    },
    generateReport: false,
    autoPrintReportMsg: false,
  });

  // Player selects a cartridge / control visibly shown on the cardboard arcade showcase
  await agent.aiAct("Click the Reload & restart button inside the live game cabinet");
  await page.keyboard.press("ArrowRight");
  await page.keyboard.press("ArrowRight");
  await page.keyboard.press("ArrowLeft");
  await page.waitForTimeout(300);

  if (hasKey) {
    await agent.aiAssert(
      "The page displays a cardboard-style arcade game showcase with visible game cartridges and a live playable game cabinet showing game status readouts"
    );
  } else {
    await expect(page.getByText(/Brick Theatre/i).first()).toBeVisible();
  }

  expect(errors).toEqual([]);
});
