import { afterEach, vi } from "vitest";
import worker from "./index";
import { usageWarnings, type UsageEnv } from "./usage";

const TOKEN = "secret-token-value";
const SCHEDULED = Date.UTC(2026, 11, 25, 6);

const run = (env: UsageEnv) =>
  worker.scheduled({ scheduledTime: SCHEDULED } as ScheduledController, env as unknown as Env & UsageEnv);

const answer = (workers: number, objects: number, duration: number): Response =>
  new Response(
    JSON.stringify({
      data: {
        viewer: {
          accounts: [
            {
              workers: [{ sum: { requests: workers } }],
              objectRequests: [{ sum: { requests: objects } }],
              objectDuration: [{ sum: { duration } }],
            },
          ],
        },
      },
      errors: null,
    }),
  );

describe("usage", () => {
  afterEach(() => {
    vi.unstubAllGlobals();
    vi.restoreAllMocks();
  });

  it("warns from 70% of each free limit", () => {
    expect(usageWarnings({ workerRequests: 69_999, durableObjectRequests: 69_999, durableObjectGbSeconds: 9_099 })).toEqual(
      [],
    );
    expect(usageWarnings({ workerRequests: 70_000, durableObjectRequests: 70_000, durableObjectGbSeconds: 9_100 })).toEqual([
      "Usage warning: Worker requests used 70000 of 100000 (70%)",
      "Usage warning: Durable Object requests used 70000 of 100000 (70%)",
      "Usage warning: Durable Object duration (GB-s) used 9100 of 13000 (70%)",
    ]);
  });

  it("does nothing without the token or the account id", async () => {
    const fetchMock = vi.fn();
    vi.stubGlobal("fetch", fetchMock);
    await run({});
    await run({ CF_API_TOKEN: TOKEN });
    await run({ CF_ACCOUNT_ID: "account" });
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("queries the previous UTC day and warns", async () => {
    const fetchMock = vi.fn<typeof fetch>(async () => answer(90_000, 10, 1));
    vi.stubGlobal("fetch", fetchMock);
    const warn = vi.spyOn(console, "warn").mockImplementation(() => undefined);
    await run({ CF_API_TOKEN: TOKEN, CF_ACCOUNT_ID: "account" });
    const body = JSON.parse(String(fetchMock.mock.calls[0]?.[1]?.body)) as { variables: unknown };
    expect(body.variables).toEqual({ accountTag: "account", date: "2026-12-24" });
    expect(warn.mock.calls).toEqual([["Usage warning: Worker requests used 90000 of 100000 (90%) on 2026-12-24"]]);
  });

  it("reports failures without the token", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => undefined);
    vi.stubGlobal("fetch", async () => new Response(TOKEN, { status: 403 }));
    await run({ CF_API_TOKEN: TOKEN, CF_ACCOUNT_ID: "account" });
    vi.stubGlobal("fetch", async () => Promise.reject(new Error(`boom ${TOKEN}`)));
    await run({ CF_API_TOKEN: TOKEN, CF_ACCOUNT_ID: "account" });
    expect(warn.mock.calls).toEqual([["Usage check failed: status 403"], ["Usage check failed: request failed"]]);
  });
});
