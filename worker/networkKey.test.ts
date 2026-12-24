import { hmacHex, networkKey } from "./networkKey";

describe("networkKey", () => {
  it("keeps IPv4 as is", () => {
    expect(networkKey("203.0.113.7")).toBe("203.0.113.7");
  });

  it("uses the first 64 bits of IPv6, expanding ::", () => {
    expect(networkKey("2001:DB8:abcd:12::1")).toBe("2001:0db8:abcd:0012");
    expect(networkKey("2001:db8::1")).toBe("2001:0db8:0000:0000");
    expect(networkKey("2001:db8:1:2:3:4:5:6")).toBe("2001:0db8:0001:0002");
    expect(networkKey("::1")).toBe("0000:0000:0000:0000");
  });

  it("gives the same key for two hosts of one /64", () => {
    expect(networkKey("2001:db8:1:2::a")).toBe(networkKey("2001:db8:1:2:ffff:eeee:dddd:cccc"));
  });

  it("treats IPv4-mapped IPv6 as IPv4", () => {
    expect(networkKey("::ffff:1.2.3.4")).toBe("1.2.3.4");
    expect(networkKey("::FFFF:102:304")).toBe("1.2.3.4");
  });

  it("returns null for invalid input", () => {
    expect(networkKey(null)).toBeNull();
    expect(networkKey("")).toBeNull();
    expect(networkKey("999.1.1.1")).toBeNull();
    expect(networkKey("1:2:3")).toBeNull();
    expect(networkKey("1::2::3")).toBeNull();
    expect(networkKey("gggg::1")).toBeNull();
    expect(networkKey("hello")).toBeNull();
  });
});

describe("hmacHex", () => {
  it("matches a known HMAC-SHA-256 vector", async () => {
    expect(await hmacHex("key", "The quick brown fox jumps over the lazy dog")).toBe(
      "f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8",
    );
  });
});
