#!/usr/bin/env node
/**
 * 列出 SQL Server 所有数据库
 * 用法: node list-databases.js <host> <port> <username> <password>
 */

const sql = require('mssql');

const args = process.argv.slice(2);
if (args.length < 4) {
  console.error(JSON.stringify({ error: 'Usage: node list-databases.js <host> <port> <username> <password>' }));
  process.exit(1);
}

const [host, port, username, password] = args;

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
      database: 'master'
    }
  };

  try {
    await sql.connect(config);
    const result = await sql.query`
      SELECT name AS database_name
      FROM sys.databases
      WHERE state = 0
      ORDER BY name
    `;
    await sql.close();
    console.log(JSON.stringify({ databases: result.recordset }));
  } catch (err) {
    console.error(JSON.stringify({ error: err.message }));
    process.exit(1);
  }
}

main();
