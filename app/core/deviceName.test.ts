import { initLanguage, setLanguage } from "./i18n";
import { deviceName, detectDevice } from "./deviceName";

const IPHONE = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_4 like Mac OS X) AppleWebKit/605.1.15 Safari/604.1";
const ANDROID = "Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 Chrome/130 Mobile Safari/537.36";
const DESKTOP = "Mozilla/5.0 (X11; Linux x86_64) Chrome/130";

describe("deviceName", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
  });

  it("detects the device family from the user agent", () => {
    expect(detectDevice(IPHONE)).toBe("iphone");
    expect(detectDevice(ANDROID)).toBe("android");
    expect(detectDevice(DESKTOP)).toBe("other");
  });

  it("builds a localized role and device name", () => {
    setLanguage("en");
    expect(deviceName("baby", IPHONE)).toBe("Baby phone (iPhone)");
    expect(deviceName("parent", ANDROID)).toBe("Parent phone (Android)");
    expect(deviceName("parent", DESKTOP)).toBe("Parent phone");
    setLanguage("ar");
    expect(deviceName("baby", ANDROID)).toBe("هاتف الطفل (Android)");
  });
});
