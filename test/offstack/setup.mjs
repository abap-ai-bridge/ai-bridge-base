// Called by the transpiled code before the first test: ABAP SQL runs against SQLite in memory.
import { SQLiteDatabaseClient } from "@abaplint/database-sqlite";

export async function setup(abap, schemas, insert) {
  // A dynamic name finds the local classes of the same class pool first. The runtime does not know that.
  Object.setPrototypeOf(abap.Classes, new Proxy({}, {
    get: (_, name) => /^(LTD|LIF)_/.test(name) ? abap.Classes[`CLAS-ZCL_AIB_MCP2_TOOL-${name}`] : undefined,
  }));
  const client = new SQLiteDatabaseClient();
  abap.context.databaseConnections["DEFAULT"] = client;
  await client.connect();
  await client.execute(schemas.sqlite);
  await client.execute(insert);
}
