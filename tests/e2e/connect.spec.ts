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
  await baby.getByRole("button", { name: "Start" }).click();
  await expect(baby.getByRole("heading", { name: "Waiting for a parent phone" })).toBeVisible();
  return baby;
};

const connectFromParent = async (parent: Page): Promise<void> => {
  await expect(parent.getByRole("heading", { name: "Baby phones nearby" })).toBeVisible();
  await expect(parent.getByText("Baby phone", { exact: true })).toBeVisible({ timeout: 2000 });
  await parent.getByRole("button", { name: "Connect" }).click();
};

const expectSameCode = async (baby: Page, parent: Page): Promise<void> => {
  await expect(baby.getByRole("heading", { name: "A parent phone wants to connect" })).toBeVisible();
  await expect(parent.getByText("Check that the baby phone shows the same code")).toBeVisible();
  const parentCode = (await parent.locator("[data-numeric]").first().textContent())?.trim() ?? "";
  expect(parentCode).toMatch(/^\d{4}$/);
  await expect(baby.locator("[data-numeric]").first()).toHaveText(parentCode);
};

test.describe("connecting two phones", () => {
  test.afterEach(async () => {
    await Promise.all(openContexts.splice(0).map((context) => context.close()));
  });

  test("parent connects, baby accepts, both show Connected", async ({ browser }) => {
    const baby = await startBaby(browser);
    const parent = await openPhone(browser, "/parent");
    await connectFromParent(parent);
    await expectSameCode(baby, parent);

    await baby.getByRole("button", { name: "Accept" }).click();

    await expect(baby.getByRole("heading", { name: "Connected" })).toBeVisible();
    await expect(parent.getByRole("heading", { name: /^Connected to/ })).toBeVisible();
  });

  test("baby declines and the parent is told", async ({ browser }) => {
    const baby = await startBaby(browser);
    const parent = await openPhone(browser, "/parent");
    await connectFromParent(parent);
    await expectSameCode(baby, parent);

    await baby.getByRole("button", { name: "Decline" }).click();

    await expect(parent.getByText("The baby phone declined.")).toBeVisible();
    await expect(baby.getByRole("heading", { name: "Waiting for a parent phone" })).toBeVisible();
    await parent.getByRole("button", { name: "Try again" }).click();
    await expect(parent.getByRole("heading", { name: "Baby phones nearby" })).toBeVisible();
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
    await expectSameCode(baby, parent);

    await baby.getByRole("button", { name: "Accept" }).click();

    await expect(baby.getByRole("heading", { name: "Connected" })).toBeVisible();
    await expect(parent.getByRole("heading", { name: /^Connected to/ })).toBeVisible();
  });
});
