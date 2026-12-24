import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { App } from "./App";
import { installDebugHooks } from "./core/debug";
import { initLanguage } from "./core/i18n";
import { initOffline } from "./core/offline";
import { initTheme } from "./core/theme";
import "./ui/fonts";
import "./ui/tokens.css";

installDebugHooks();
initTheme();
initLanguage();
initOffline({ isSessionActive: () => false });

const container = document.getElementById("root");
if (!container) throw new Error("Root element missing");

createRoot(container).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
