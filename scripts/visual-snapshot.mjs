import { mkdir } from "node:fs/promises";
import path from "node:path";

const args = process.argv.slice(2);
const argValue = (flag, fallback) => {
  const idx = args.indexOf(flag);
  return idx !== -1 && args[idx + 1] ? args[idx + 1] : fallback;
};

const baseUrl = argValue("--url", process.env.BASE_URL || "http://localhost:5000").replace(/\/$/, "");
const scenarios = argValue("--scenarios", "clear-day,storm-warning,offline-stale")
  .split(",")
  .map((s) => s.trim())
  .filter(Boolean);
const outDir = path.resolve(process.cwd(), ".visual-proof");

const viewports = [
  { name: "mobile", width: 390, height: 844 },
  { name: "desktop", width: 1280, height: 800 },
];

let chromium;
try {
  ({ chromium } = await import("playwright"));
} catch {
  console.error("Playwright is not installed for Node. Install it with: npm i -D playwright && npx playwright install chromium");
  process.exit(1);
}

await mkdir(outDir, { recursive: true });

const browser = await chromium.launch();
try {
  for (const scenario of scenarios) {
    const targetUrl = `${baseUrl}/?mock=${encodeURIComponent(scenario)}`;
    for (const vp of viewports) {
      const context = await browser.newContext({ viewport: { width: vp.width, height: vp.height } });
      const page = await context.newPage();
      const errors = [];
      page.on("pageerror", (err) => errors.push(err.message));

      await page.goto(targetUrl, { waitUntil: "networkidle", timeout: 30000 });
      await page.waitForSelector(".dashboard, .notice", { timeout: 20000 });
      await page.waitForTimeout(300);

      const outPath = path.join(outDir, `${scenario}-${vp.name}.png`);
      await page.screenshot({ path: outPath, fullPage: false });
      console.log(`Captured ${outPath}${errors.length ? ` (page errors: ${errors.length})` : ""}`);

      await context.close();
      if (errors.length > 0) {
        throw new Error(`Page errors on ${targetUrl} (${vp.name}): ${errors.join("; ")}`);
      }
    }
  }
} finally {
  await browser.close();
}
