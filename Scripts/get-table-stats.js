#!/usr/bin/env node
/**
 * 获取表数据量统计
 * 用法: node get-table-stats.js <host> <port> <username> <password> <database>
 */

const sql = require('mssql');

const args = process.argv.slice(2);
if (args.length < 5) {
  console.error(JSON.stringify({ error: 'Usage: node get-table-stats.js <host> <port> <username> <password> <database>' }));
  process.exit(1);
}

const [host, port, username, password, database] = args;

async function main() {
  const config = {
    server: host,
    port: parseInt(port, 10),
    authentication: {
      type: 'default',
      options: { userName: username, password: password }
    },
    options: {
      encrypt: false,
      trustServerCertificate: true,
      database: database
    }
  };

  try {
    await sql.connect(config);
    const result = await sql.query`
      SELECT
        t.name AS table_name,
        s.name AS schema_name,
        p.rows AS row_count
      FROM sys.tables t
      INNER JOIN sys.schemas s ON t.schema_id = s.schema_id
      INNER JOIN sys.partitions p ON t.object_id = p.object_id
      WHERE p.index_id IN (0, 1)
      ORDER BY p.rows DESC
    `;
    await sql.close();
    console.log(JSON.stringify({ tables: result.recordset }));
  } catch (err) {
    console.error(JSON.stringify({ error: err.message }));
    process.exit(1);
  }
}

main();
