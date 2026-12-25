import { parsePeerMessage } from "./peerProtocol";

describe("parsePeerMessage", () => {
  it("accepts a valid status", () => {
    const raw = JSON.stringify({ t: "status", charging: "charging", wake: "held", camera: true, mic: true, faults: ["wake", "lost"] });
    expect(parsePeerMessage(raw)).toEqual({
      t: "status",
      charging: "charging",
      wake: "held",
      camera: true,
      mic: true,
      faults: ["lost", "wake"],
      light: 0,
      torch: "unsupported",
      exposure: false,
    });
  });

  it("keeps the light, torch and exposure of a status", () => {
    const sent = { t: "status", charging: "charging", wake: "held", camera: true, mic: true, faults: [], light: 0.6, torch: "on", exposure: true };
    expect(parsePeerMessage(JSON.stringify(sent))).toEqual(sent);
  });

  it("accepts the declared control messages", () => {
    expect(parsePeerMessage('{"t":"settings","cry":"low","move":"high","lang":"ar"}')).toEqual({
      t: "settings",
      cry: "low",
      move: "high",
      lang: "ar",
    });
    expect(parsePeerMessage('{"t":"fault","kind":"screen_off"}')).toEqual({ t: "fault", kind: "screen_off" });
    expect(parsePeerMessage('{"t":"light","level":0.5}')).toEqual({ t: "light", level: 0.5 });
    expect(parsePeerMessage('{"t":"torch","on":true}')).toEqual({ t: "torch", on: true });
  });

  it("drops unknown fields from a valid status", () => {
    const raw = JSON.stringify({ t: "status", charging: "unknown", wake: "refused", camera: false, mic: true, faults: [], extra: 1 });
    expect(parsePeerMessage(raw)).toEqual({ t: "status", charging: "unknown", wake: "refused", camera: false, mic: true, faults: [], light: 0, torch: "unsupported", exposure: false });
  });

  it.each([
    ["not json", "{"],
    ["an array", "[]"],
    ["an unknown type", '{"t":"boom"}'],
    ["a bad charging value", '{"t":"status","charging":"yes","wake":"held","camera":true,"mic":true,"faults":[]}'],
    ["a missing field", '{"t":"status","charging":"charging","wake":"held","camera":true,"faults":[]}'],
    ["missing faults", '{"t":"status","charging":"charging","wake":"held","camera":true,"mic":true}'],
    ["an unknown fault", '{"t":"status","charging":"charging","wake":"held","camera":true,"mic":true,"faults":["boom"]}'],
    ["an invalid torch value", '{"t":"status","charging":"charging","wake":"held","camera":true,"mic":true,"faults":[],"torch":"yes"}'],
    ["a status light above 1", '{"t":"status","charging":"charging","wake":"held","camera":true,"mic":true,"faults":[],"light":2}'],
    ["a non boolean exposure", '{"t":"status","charging":"charging","wake":"held","camera":true,"mic":true,"faults":[],"exposure":1}'],
    ["an unknown fault message", '{"t":"fault","kind":"boom"}'],
    ["settings without a language", '{"t":"settings","cry":"low","move":"low"}'],
    ["a light level above 1", '{"t":"light","level":2}'],
    ["a non boolean torch", '{"t":"torch","on":"yes"}'],
    ["a bad sensitivity", '{"t":"settings","cry":"max","move":"low","lang":"en"}'],
  ])("rejects %s", (_name, raw) => {
    expect(parsePeerMessage(raw)).toBeNull();
  });

  it("rejects non-string and oversized input", () => {
    expect(parsePeerMessage(new ArrayBuffer(4))).toBeNull();
    expect(parsePeerMessage(`{"t":"torch","on":true,"pad":"${"x".repeat(3000)}"}`)).toBeNull();
  });
});
