import { expect, test, type Browser, type BrowserContext, type Page } from "@playwright/test";

const openContexts: BrowserContext[] = [];

const openPhone = async (browser: Browser, path: string): Promise<Page> => {
  const context = await browser.newContext();
  openContexts.push(context);
  await context.addInitScript(() => localStorage.setItem("nunu.lang", "en"));
  const page = await context.newPage();
  await page.goto(path);
  return page;
};

const startBaby = async (browser: Browser): Promise<Page> => {
  const baby = await openPhone(browser, "/baby");
  await expect(baby.getByRole("heading", { name: "Waiting for a parent phone" })).toBeVisible();
  return baby;
};

const connectFromParent = async (parent: Page): Promise<void> => {
  await expect(parent.getByRole("heading", { name: "Baby phones nearby" })).toBeVisible();
  await expect(parent.getByText("Baby phone", { exact: true })).toBeVisible({
    timeout: 2000,
  });
  await parent.getByRole("button", { name: "Connect" }).click();
};

test.describe("connecting two phones", () => {
  test.afterEach(async () => {
    await Promise.all(openContexts.splice(0).map((context) => context.close()));
  });

  test("parent connects, baby accepts, both go live", async ({ browser }) => {
    const baby = await startBaby(browser);
    const parent = await openPhone(browser, "/parent");
    await connectFromParent(parent);
    await expect(baby.getByRole("button", { name: "Show the camera preview" })).toBeVisible();
    await expect(parent.getByRole("button", { name: "End" })).toBeVisible();
  });

  test("waiting has no camera element and Back returns to the role screen", async ({ browser }) => {
    const baby = await startBaby(browser);
    await expect(baby.locator("video")).toHaveCount(0);
    await baby.getByRole("button", { name: "Back" }).click();
    await expect(baby.getByRole("heading", { name: "What is this phone for?" })).toBeVisible();
  });

  test("a QR code connects a parent phone that opens the link", async ({ browser }) => {
    const baby = await startBaby(browser);
    await baby.getByRole("button", { name: "Show QR code" }).click();
    const canvas = baby.locator("canvas[data-qr-url]");
    await expect(canvas).toBeVisible();
    const url = await canvas.getAttribute("data-qr-url");
    expect(url).toMatch(/\/parent\?qr=[\w.%-]+$/);

    const parent = await openPhone(browser, url ?? "/parent");
    await connectFromParent(parent);
    await expect(baby.getByRole("button", { name: "Show the camera preview" })).toBeVisible();
    await expect(parent.getByRole("button", { name: "End" })).toBeVisible();
  });
});
