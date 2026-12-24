import worker from "./index";

describe("worker", () => {
  it("answers health checks", async () => {
    const response = worker.fetch(new Request("https://nunu.test/api/health"));
    expect(response.status).toBe(200);
    expect(response.headers.get("cache-control")).toBe("no-store");
    expect(await response.json()).toEqual({ ok: true });
  });

  it("returns 404 for unknown api paths", async () => {
    const response = worker.fetch(new Request("https://nunu.test/api/nope"));
    expect(response.status).toBe(404);
    expect(await response.json()).toEqual({ error: "not_found" });
  });

  it("rejects non-GET on health with 405", () => {
    const response = worker.fetch(new Request("https://nunu.test/api/health", { method: "POST" }));
    expect(response.status).toBe(405);
  });
});
