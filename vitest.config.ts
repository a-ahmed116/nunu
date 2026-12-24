import react from "@vitejs/plugin-react";
import { defineConfig } from "vitest/config";

export default defineConfig({
  plugins: [react()],
  test: {
    globals: true,
    setupFiles: ["./app/test-setup.ts"],
    projects: [
      {
        extends: true,
        test: {
          name: "app",
          environment: "jsdom",
          include: ["app/**/*.test.{ts,tsx}"],
        },
      },
      {
        resolve: { alias: { "cloudflare:workers": new URL("./worker/test/cloudflareWorkersStub.ts", import.meta.url).pathname } },
        test: {
          name: "worker",
          environment: "node",
          include: ["worker/**/*.test.ts", "shared/**/*.test.ts"],
        },
      },
    ],
  },
});
