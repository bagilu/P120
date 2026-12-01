import { initI18n, languageUrl } from "./i18n.js?v=1.4.2";
initI18n();
const params = new URLSearchParams(location.search);
const code = String(params.get("code") || "").replace(/\D/g, "").slice(0, 6);
if (code.length === 6) { const target = new URL(languageUrl("transfer.html")); target.searchParams.set("code", code); location.replace(target); }
