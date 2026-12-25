import { defineConfig } from "@vite-pwa/assets-generator/config";

const background = "#1B1030";

export default defineConfig({
  preset: {
    transparent: { sizes: [192, 512], favicons: [], padding: 0 },
    maskable: { sizes: [512], padding: 0, resizeOptions: { background } },
    apple: { sizes: [180], padding: 0, resizeOptions: { background } },
  },
  images: ["app/public/icon.svg"],
});
