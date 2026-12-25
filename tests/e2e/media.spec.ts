import { expect, test, type Browser, type BrowserContext, type Page } from "@playwright/test";

interface StatsSummary {
  rttMs: number | null;
  framesPerSecond: number | null;
  jitterBufferDelayMs: number | null;
  packetsLost: number;
  localCandidateType: string | null;
  remoteCandidateType: string | null;
}

interface DebugWindow {
  __nunuStats?: () => Promise<Record<string, StatsSummary>>;
  __nunuDebug?: { dropSignaling: () => void };
}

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
  await expect(baby.getByRole("heading", { name: "Waiting for a parent phone" })).toBeVisible();
  const parent = await openPhone(browser, "/parent?debug=1");
  await expect(parent.getByText("Baby phone", { exact: true })).toBeVisible({ timeout: 5000 });
  await parent.getByRole("button", { name: "Connect" }).click();
  await expect(parent.getByText("Live", { exact: true })).toBeVisible({ timeout: 15_000 });
  return { baby, parent };
};

const videoTime = (page: Page): Promise<number> => page.locator("video").evaluate((video: HTMLVideoElement) => video.currentTime);

const expectVideoAdvancing = async (page: Page): Promise<void> => {
  await expect.poll(() => page.locator("video").evaluate((video: HTMLVideoElement) => video.videoWidth)).toBeGreaterThan(0);
  const before = await videoTime(page);
  await page.waitForTimeout(2000);
  expect(await videoTime(page)).toBeGreaterThan(before);
};

test.describe("live video and sound", () => {
  test.afterEach(async () => {
    await Promise.all(openContexts.splice(0).map((context) => context.close()));
  });

  test("the parent sees and hears the baby over a local path", async ({ browser }) => {
    const { baby, parent } = await goLive(browser);

    await expectVideoAdvancing(parent);
    const liveAudioTracks = await parent
      .locator("video")
      .evaluate((video: HTMLVideoElement) =>
        video.srcObject instanceof MediaStream ? video.srcObject.getAudioTracks().filter((track) => track.readyState === "live").length : 0,
      );
    expect(liveAudioTracks).toBe(1);

    const lit = await parent.getByRole("meter").evaluate(
      (meter) =>
        new Promise<boolean>((resolve) => {
          const check = (): boolean => Number(meter.getAttribute("aria-valuenow")) > 0;
          if (check()) return resolve(true);
          const observer = new MutationObserver(() => {
            if (check()) {
              observer.disconnect();
              resolve(true);
            }
          });
          observer.observe(meter, { attributes: true, attributeFilter: ["aria-valuenow"] });
          setTimeout(() => {
            observer.disconnect();
            resolve(false);
          }, 5000);
        }),
    );
    expect(lit).toBe(true);

    const stats = await parent.evaluate(() => (window as unknown as DebugWindow).__nunuStats?.());
    const summary = Object.values(stats ?? {})[0];
    console.log("parent stats", JSON.stringify(summary));
    expect(summary).toBeDefined();
    expect(["host", "prflx"]).toContain(summary?.localCandidateType);
    expect(["host", "prflx"]).toContain(summary?.remoteCandidateType);

    await expect(baby.getByText("Connected to 1 parent phone")).toBeVisible();
    await expect(baby.getByRole("button", { name: "End" })).toBeVisible();
  });

  test("video keeps playing and the session resumes after the baby's signaling drops", async ({ browser }) => {
    const { baby, parent } = await goLive(browser);
    const accepted: string[] = [];
    baby.on("websocket", (socket) => {
      socket.on("framereceived", (frame) => {
        if (typeof frame.payload === "string" && frame.payload.includes('"t":"accepted"')) accepted.push(frame.payload);
      });
    });
    await expectVideoAdvancing(parent);

    await baby.evaluate(() => (window as unknown as DebugWindow).__nunuDebug?.dropSignaling());
    await expect.poll(() => accepted.length, { timeout: 10_000 }).toBeGreaterThan(0);

    await expectVideoAdvancing(parent);
    await expect(parent.getByText("Live", { exact: true })).toBeVisible();
    await expect(parent.getByRole("button", { name: "End" })).toBeVisible();
    await expect(baby.getByText("Connected to 1 parent phone")).toBeVisible();
  });

  test("Flash lights the baby phone's screen when its camera has no torch", async ({ browser }) => {
    const { baby, parent } = await goLive(browser);
    const flash = parent.getByRole("button", { name: "Flash" });
    const screenFlash = baby.getByRole("button", { name: "Tap to turn off the light" });

    await flash.click();
    await expect(screenFlash).toBeVisible();
    await expect(flash).toHaveAttribute("aria-pressed", "true");
    await expectVideoAdvancing(parent);

    await screenFlash.click();
    await expect(baby.getByRole("button", { name: "End" })).toBeVisible();
    await expect(flash).toHaveAttribute("aria-pressed", "false");
  });

  test("Night mode draws over the live video and comes off again", async ({ browser }) => {
    const { parent } = await goLive(browser);
    const night = parent.getByRole("button", { name: "Night mode" });
    const canvas = parent.getByTestId("night-video");
    const size = (element: HTMLCanvasElement | HTMLVideoElement): number[] =>
      element instanceof HTMLVideoElement ? [element.videoWidth, element.videoHeight] : [element.width, element.height];

    await expectVideoAdvancing(parent);
    await night.click();
    await expect(canvas).toBeVisible();
    await expect.poll(async () => canvas.evaluate(size)).toEqual(await parent.locator("video").evaluate(size));
    await expectVideoAdvancing(parent);

    await night.click();
    await expect(canvas).toHaveCount(0);
  });

  test("ending from the parent returns both phones to waiting", async ({ browser }) => {
    const { baby, parent } = await goLive(browser);
    await parent.getByRole("button", { name: "End" }).click();
    await expect(parent.getByRole("heading", { name: "Baby phones nearby" })).toBeVisible();
    await expect(baby.getByRole("heading", { name: "Waiting for a parent phone" })).toBeVisible();
  });

  test("ending from the baby returns it to the role screen and frees the parent", async ({ browser }) => {
    const { baby, parent } = await goLive(browser);
    await baby.getByRole("button", { name: "End" }).click();
    await expect(baby.getByRole("heading", { name: "What is this phone for?" })).toBeVisible();
    await expect(parent.getByRole("heading", { name: "Baby phones nearby" })).toBeVisible();
  });
});
