import { promises as fs } from 'node:fs';
import path from 'node:path';

import { resolveDriveConfigFromEnvOrFile } from './config.js';
import {
  GoogleDriveClient as BaseGoogleDriveClient,
  InMemoryDriveStore,
  ReadThroughLedgerReader,
  type GoogleDriveClientConfig,
} from './driveCore.js';
import type { DriveFile, DriveStore, LedgerSnapshot } from './types.js';

export { InMemoryDriveStore, ReadThroughLedgerReader, type GoogleDriveClientConfig };

/**
 * Local filesystem Drive mirror (`snapshots/`, `changelog/`, `mcp_inbox/`) for
 * offline CLI testing and verification without Google Drive network calls.
 */
export class LocalFsDriveStore implements DriveStore {
  constructor(private readonly rootDir: string) {}

  async readLatestSnapshot(): Promise<LedgerSnapshot | null> {
    const snapPath = path.join(this.rootDir, 'snapshots', 'latest_ledger.json');
    try {
      const raw = await fs.readFile(snapPath, 'utf8');
      return JSON.parse(raw) as LedgerSnapshot;
    } catch {
      return null;
    }
  }

  async listChangelogFiles(): Promise<DriveFile[]> {
    return this.readJsonDir(path.join(this.rootDir, 'changelog'));
  }

  async listMcpInboxFiles(): Promise<DriveFile[]> {
    return this.readJsonDir(path.join(this.rootDir, 'mcp_inbox'));
  }

  async writeMcpInboxFile(fileName: string, jsonContent: string): Promise<void> {
    const dir = path.join(this.rootDir, 'mcp_inbox');
    await fs.mkdir(dir, { recursive: true });
    await fs.writeFile(path.join(dir, fileName), jsonContent, 'utf8');
  }

  private async readJsonDir(dirPath: string): Promise<DriveFile[]> {
    try {
      const names = await fs.readdir(dirPath);
      const out: DriveFile[] = [];
      for (const name of names) {
        if (!name.endsWith('.json') || name.endsWith('.tmp.json')) continue;
        const full = path.join(dirPath, name);
        const stat = await fs.stat(full);
        const content = await fs.readFile(full, 'utf8');
        out.push({
          id: name,
          name,
          modifiedTime: stat.mtime.toISOString(),
          content,
        });
      }
      return out.sort((a, b) => a.name.localeCompare(b.name));
    } catch {
      return [];
    }
  }
}

/**
 * Node.js GoogleDriveClient extending runtime-agnostic `BaseGoogleDriveClient`
 * with `.fromEnv()` local credential file resolution (`~/.ezwallet-mcp.json`).
 */
export class GoogleDriveClient extends BaseGoogleDriveClient {
  static fromEnv(): GoogleDriveClient {
    return new GoogleDriveClient(resolveDriveConfigFromEnvOrFile());
  }
}

export function createGoogleDriveClientFromEnv(): GoogleDriveClient {
  return GoogleDriveClient.fromEnv();
}
