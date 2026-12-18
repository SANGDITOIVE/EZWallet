import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';

import { GoogleDriveClient, LocalFsDriveStore } from './driveClient.js';
import { registerFinanceTools } from './tools.js';

async function main() {
  const localDir = process.env.FINANCEOS_LOCAL_SYNC_DIR?.trim();
  const store = localDir
    ? new LocalFsDriveStore(localDir)
    : GoogleDriveClient.fromEnv();

  const server = new McpServer({
    name: 'financeos-mcp',
    version: '1.0.0',
  });

  registerFinanceTools(server, store);

  const transport = new StdioServerTransport();
  await server.connect(transport);
}

main().catch((err) => {
  console.error('financeos-mcp fatal error:', err);
  process.exit(1);
});
