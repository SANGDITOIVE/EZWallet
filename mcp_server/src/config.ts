import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

export interface StoredMcpCredentials {
  clientId?: string;
  clientSecret?: string;
  refreshToken?: string;
  updatedAt?: string;
}

export function getDefaultCredentialsPath(): string {
  const override = process.env.EZWALLET_MCP_CONFIG?.trim();
  if (override) return override;
  return path.join(os.homedir(), '.ezwallet-mcp.json');
}

export function readSavedMcpCredentials(
  filePath: string = getDefaultCredentialsPath()
): StoredMcpCredentials | null {
  try {
    if (!fs.existsSync(filePath)) return null;
    const raw = fs.readFileSync(filePath, 'utf8');
    const parsed = JSON.parse(raw) as StoredMcpCredentials;
    if (!parsed || typeof parsed !== 'object') return null;
    return {
      clientId: typeof parsed.clientId === 'string' ? parsed.clientId.trim() : undefined,
      clientSecret:
        typeof parsed.clientSecret === 'string' ? parsed.clientSecret.trim() : undefined,
      refreshToken:
        typeof parsed.refreshToken === 'string' ? parsed.refreshToken.trim() : undefined,
      updatedAt: typeof parsed.updatedAt === 'string' ? parsed.updatedAt : undefined,
    };
  } catch {
    return null;
  }
}

export function saveMcpCredentials(
  creds: StoredMcpCredentials,
  filePath: string = getDefaultCredentialsPath()
): string {
  const dir = path.dirname(filePath);
  fs.mkdirSync(dir, { recursive: true });
  const payload: StoredMcpCredentials = {
    clientId: creds.clientId?.trim() || undefined,
    clientSecret: creds.clientSecret?.trim() || undefined,
    refreshToken: creds.refreshToken?.trim() || undefined,
    updatedAt: new Date().toISOString(),
  };
  fs.writeFileSync(filePath, `${JSON.stringify(payload, null, 2)}\n`, {
    encoding: 'utf8',
    mode: 0o600,
  });
  return filePath;
}

export function resolveDriveConfigFromEnvOrFile(
  filePath: string = getDefaultCredentialsPath()
): {
  accessToken?: string;
  refreshToken?: string;
  clientId?: string;
  clientSecret?: string;
} {
  const saved = readSavedMcpCredentials(filePath);
  return {
    accessToken: process.env.GOOGLE_ACCESS_TOKEN?.trim() || undefined,
    refreshToken:
      process.env.GOOGLE_REFRESH_TOKEN?.trim() || saved?.refreshToken || undefined,
    clientId: process.env.GOOGLE_CLIENT_ID?.trim() || saved?.clientId || undefined,
    clientSecret:
      process.env.GOOGLE_CLIENT_SECRET?.trim() || saved?.clientSecret || undefined,
  };
}
