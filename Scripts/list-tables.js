#!/usr/bin/env node
/**
 * 列出数据库中的所有表
 * 用法: node list-tables.js <host> <port> <username> <password> <database>
 */

const sql = require('mssql');

const args = process.argv.slice(2);
if (args.length < 5) {
  console.error(JSON.stringify({ error: 'Usage: node list-tables.js <host> <port> <username> <password> <database>' }));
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
        t.TABLE_SCHEMA + '.' + t.TABLE_NAME AS full_name,
        t.TABLE_NAME AS table_name,
        t.TABLE_TYPE AS type
      FROM INFORMATION_SCHEMA.Tables t
      WHERE t.TABLE_TYPE IN ('BASE TABLE', 'VIEW')
      ORDER BY t.TABLE_SCHEMA, t.TABLE_NAME
    `;
    await sql.close();
    console.log(JSON.stringify({ tables: result.recordset }));
  } catch (err) {
    console.error(JSON.stringify({ error: err.message }));
    process.exit(1);
  }
}

main();
