import { parsePeerMessage } from "./peerProtocol";

describe("parsePeerMessage", () => {
  it("accepts a valid status", () => {
    const raw = JSON.stringify({ t: "status", charging: "charging", wake: "held", camera: true, mic: true });
    expect(parsePeerMessage(raw)).toEqual({ t: "status", charging: "charging", wake: "held", camera: true, mic: true });
  });

  it("accepts the declared control messages", () => {
    expect(parsePeerMessage('{"t":"settings","cry":"low","move":"high"}')).toEqual({ t: "settings", cry: "low", move: "high" });
    expect(parsePeerMessage('{"t":"light","level":0.5}')).toEqual({ t: "light", level: 0.5 });
    expect(parsePeerMessage('{"t":"torch","on":true}')).toEqual({ t: "torch", on: true });
  });

  it("drops unknown fields from a valid status", () => {
    const raw = JSON.stringify({ t: "status", charging: "unknown", wake: "refused", camera: false, mic: true, extra: 1 });
    expect(parsePeerMessage(raw)).toEqual({ t: "status", charging: "unknown", wake: "refused", camera: false, mic: true });
  });

  it.each([
    ["not json", "{"],
    ["an array", "[]"],
    ["an unknown type", '{"t":"boom"}'],
    ["a bad charging value", '{"t":"status","charging":"yes","wake":"held","camera":true,"mic":true}'],
    ["a missing field", '{"t":"status","charging":"charging","wake":"held","camera":true}'],
    ["a light level above 1", '{"t":"light","level":2}'],
    ["a non boolean torch", '{"t":"torch","on":"yes"}'],
    ["a bad sensitivity", '{"t":"settings","cry":"max","move":"low"}'],
  ])("rejects %s", (_name, raw) => {
    expect(parsePeerMessage(raw)).toBeNull();
  });

  it("rejects non-string and oversized input", () => {
    expect(parsePeerMessage(new ArrayBuffer(4))).toBeNull();
    expect(parsePeerMessage(`{"t":"torch","on":true,"pad":"${"x".repeat(3000)}"}`)).toBeNull();
  });
});
