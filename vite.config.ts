import { cloudflare } from "@cloudflare/vite-plugin";
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";
import { VitePWA } from "vite-plugin-pwa";

export default defineConfig({
  root: "app",
  publicDir: "public",
  build: { outDir: "../dist", emptyOutDir: true, target: ["safari15", "chrome100"] },
  plugins: [
    react(),
    VitePWA({
      strategies: "injectManifest",
      srcDir: "sw",
      filename: "sw.ts",
      registerType: "prompt",
      injectRegister: false,
      manifest: {
        name: "نونو — مراقبة الطفل",
        short_name: "نونو",
        lang: "ar",
        dir: "rtl",
        display: "standalone",
        start_url: "/",
        scope: "/",
        background_color: "#1B1030",
        theme_color: "#1B1030",
        icons: [
          { src: "pwa-192x192.png", sizes: "192x192", type: "image/png" },
          { src: "pwa-512x512.png", sizes: "512x512", type: "image/png" },
          { src: "maskable-icon-512x512.png", sizes: "512x512", type: "image/png", purpose: "maskable" },
        ],
      },
      injectManifest: {
        globPatterns: ["**/*.{js,css,html,woff2,svg,png,webmanifest,mp4}"],
      },
    }),
    cloudflare({ configPath: "../wrangler.jsonc" }),
  ],
});
