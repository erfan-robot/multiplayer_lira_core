import { defineConfig } from "vite";
import { fileURLToPath } from "node:url";
// The two local game projects share the same generated package at the root.
export default defineConfig({
  server: { fs: { allow: [fileURLToPath(new URL("../../", import.meta.url))] } },
  optimizeDeps: { exclude: ["@babylonjs/havok"] },
  build: { target: "es2022" },
});
