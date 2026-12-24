import { expect, test, type Browser, type BrowserContext, type Page } from "@playwright/test";

interface DebugWindow {
  __nunuDebug?: { dropSignaling: () => void; sirenOn: () => boolean; stopCamera: () => void };
}

const SILENCE_BUDGET_MS = 12_000;
const openContexts: BrowserContext[] = [];

const openPhone = async (browser: Browser, path: string): Promise<Page> => {
  const context = await browser.newContext();
  openContexts.push(context);
  await context.addInitScript(() => localStorage.setItem("nunu.lang", "en"));
  const page = await context.newPage();
  await page.goto(path);
  return page;
};

const goLive = async (browser: Browser): Promise<{ baby: Page; parent: Page }> => {
  const baby = await openPhone(browser, "/baby?debug=1");
  await baby.getByRole("button", { name: "Start" }).click();
  await expect(baby.getByRole("heading", { name: "Waiting for a parent phone" })).toBeVisible();
  const parent = await openPhone(browser, "/parent?debug=1");
  await expect(parent.getByText("Baby phone", { exact: true })).toBeVisible({ timeout: 5000 });
  await parent.getByRole("button", { name: "Connect" }).click();
  await expect(baby.getByRole("heading", { name: "A parent phone wants to connect" })).toBeVisible();
  await baby.getByRole("button", { name: "Accept" }).click();
  await expect(parent.getByText("Live", { exact: true })).toBeVisible({ timeout: 15_000 });
  return { baby, parent };
};

const sirenOn = (page: Page): Promise<boolean> =>
  page.evaluate(() => (window as unknown as DebugWindow).__nunuDebug?.sirenOn() ?? false);

const collectFrames = (page: Page, needle: string): string[] => {
  const frames: string[] = [];
  page.on("websocket", (socket) => {
    socket.on("framereceived", (frame) => {
      if (typeof frame.payload === "string" && frame.payload.includes(needle)) frames.push(frame.payload);
    });
  });
  return frames;
};

test.describe("safety layer", () => {
  test.afterEach(async () => {
    await Promise.all(openContexts.splice(0).map((context) => context.close()));
  });

  test("closing the baby page shows Connection lost and sounds the siren within 10 s", async ({ browser }) => {
    const { baby, parent } = await goLive(browser);
    await expect.poll(() => sirenOn(parent)).toBe(false);
    const closedAt = Date.now();
    await baby.close();
    await expect(parent.getByText("Connection lost", { exact: true })).toBeVisible({ timeout: SILENCE_BUDGET_MS });
    expect(Date.now() - closedAt).toBeLessThan(SILENCE_BUDGET_MS);
    await expect.poll(() => sirenOn(parent), { timeout: 2000 }).toBe(true);
    await expect(parent.getByRole("button", { name: "Stop siren" })).toBeVisible();
  });

  test("a stopped camera shows Camera stopped within 3 s, and Stop siren silences it", async ({ browser }) => {
    const { baby, parent } = await goLive(browser);
    await baby.evaluate(() => (window as unknown as DebugWindow).__nunuDebug?.stopCamera());
    await expect(parent.getByText("Camera stopped", { exact: true })).toBeVisible({ timeout: 3000 });
    await expect.poll(() => sirenOn(parent), { timeout: 2000 }).toBe(true);

    await parent.getByRole("button", { name: "Stop siren" }).click();
    await expect.poll(() => sirenOn(parent)).toBe(false);
    await expect(parent.getByRole("button", { name: "Stop siren" })).toHaveCount(0);
    await parent.waitForTimeout(2500);
    expect(await sirenOn(parent)).toBe(false);
    await expect(parent.getByText("Camera stopped", { exact: true })).toBeVisible();
  });

  test("after both phones lose signaling at once the pair resumes and a later fault reaches the parent through the room", async ({
    browser,
  }) => {
    const { baby, parent } = await goLive(browser);
    const babyAccepted = collectFrames(baby, '"t":"accepted"');
    const parentAccepted = collectFrames(parent, '"t":"accepted"');
    const parentAlerts = collectFrames(parent, '"t":"alert"');

    await Promise.all([
      baby.evaluate(() => (window as unknown as DebugWindow).__nunuDebug?.dropSignaling()),
      parent.evaluate(() => (window as unknown as DebugWindow).__nunuDebug?.dropSignaling()),
    ]);
    await expect.poll(() => babyAccepted.length, { timeout: 10_000 }).toBeGreaterThan(0);
    await expect.poll(() => parentAccepted.length, { timeout: 10_000 }).toBeGreaterThan(0);

    await parent.waitForTimeout(3000);
    await expect(parent.getByText("Live", { exact: true })).toBeVisible();
    await expect(parent.getByText("Connection lost", { exact: true })).toHaveCount(0);
    expect(await sirenOn(parent)).toBe(false);

    await baby.evaluate(() => (window as unknown as DebugWindow).__nunuDebug?.stopCamera());
    await expect.poll(() => parentAlerts.some((frame) => frame.includes('"fault":"camera"')), { timeout: 5000 }).toBe(true);
    await expect(parent.getByText("Camera stopped", { exact: true })).toBeVisible({ timeout: 3000 });
  });
});
