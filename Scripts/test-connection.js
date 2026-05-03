#!/usr/bin/env node
/**
 * SQL Server 连接测试脚本
 * 用法: node test-connection.js <host> <port> <username> <password> <database>
 */

const sql = require('mssql');

const args = process.argv.slice(2);
if (args.length < 5) {
  console.error(JSON.stringify({ error: 'Usage: node test-connection.js <host> <port> <username> <password> <database>' }));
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
    const result = await sql.query`SELECT 1 AS test`;
    await sql.close();
    console.log(JSON.stringify({ success: true }));
  } catch (err) {
    console.error(JSON.stringify({ success: false, error: err.message }));
    process.exit(1);
  }
}

main();
