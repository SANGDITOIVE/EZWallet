import { mkdirSync, writeFileSync } from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const rootDir = path.resolve(import.meta.dirname, "..");
const srcConfig = path.join(rootDir, "src", "config", "splashConfig.ts");
const targetJson = path.resolve(
  rootDir,
  "..",
  "finance_app",
  "budget",
  "assets",
  "config",
  "splash.config.json"
);

mkdirSync(path.dirname(targetJson), { recursive: true });

const mod = await import(pathToFileURL(srcConfig).href);
writeFileSync(
  targetJson,
  JSON.stringify(mod.SPLASH_CONFIG_DATA, null, 2) + "\n",
  "utf8"
);

console.log(`Exported splash.config.json -> ${targetJson}`);
