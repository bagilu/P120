import { P120Api } from "./api.js?v=1.4.2";
import { Workspace } from "./workspace.js?v=1.4.2";
import { normalizeRoomCode } from "./utils.js?v=1.4.2";
import { initI18n, t } from "./i18n.js?v=1.4.2";

function validateConfig(config) {
  if (!config) return t("config.missing");
  const required = ["SUPABASE_URL", "SUPABASE_ANON_KEY", "EDGE_FUNCTION_NAME", "STORAGE_BUCKET"];
  const missing = required.filter((key) => !config[key] || String(config[key]).includes("YOUR_"));
  if (missing.length) return t("config.incomplete", { fields: missing.join(", ") });
  if (!/^https:\/\/[a-z0-9-]+\.supabase\.co$/i.test(config.SUPABASE_URL.replace(/\/$/, ""))) return t("config.url");
  if (config.EDGE_FUNCTION_NAME !== "P120-transfer-api" || config.STORAGE_BUCKET !== "p120-temp-files") return t("config.backend");
  return null;
}

initI18n();
const error = validateConfig(window.P120_CONFIG); const alert = document.getElementById("config-alert");
if (error) { alert.textContent = error; alert.hidden = false; document.querySelectorAll("button,input,textarea").forEach((el) => { el.disabled = true; }); }
else { const workspace = new Workspace(new P120Api(window.P120_CONFIG)); const code = normalizeRoomCode(new URLSearchParams(window.location.search).get("code")); if (code.length === 6) workspace.joinRoom(code); }
