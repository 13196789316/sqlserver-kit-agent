#!/usr/bin/env node
/**
 * 执行 SQL 查询
 * 用法: node execute-query.js <host> <port> <username> <password> <database> <sql>
 */

const sql = require('mssql');

// 安全检查：禁止写操作
const DANGEROUS_PATTERNS = /\b(INSERT|UPDATE|DELETE|DROP|TRUNCATE|ALTER|CREATE|EXEC|EXECUTE|XP_|SP_)\b/i;

const args = process.argv.slice(2);
if (args.length < 6) {
  console.error(JSON.stringify({ error: 'Usage: node execute-query.js <host> <port> <username> <password> <database> <sql>' }));
  process.exit(1);
}

const [host, port, username, password, database, ...sqlParts] = args;
const querySql = sqlParts.join(' ');

// 安全检查
if (DANGEROUS_PATTERNS.test(querySql)) {
  console.error(JSON.stringify({
    error: '安全错误：禁止执行写操作SQL（INSERT/UPDATE/DELETE/DROP等）',
    code: 'SECURITY_VIOLATION'
  }));
  process.exit(1);
}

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

  const startTime = Date.now();

  try {
    await sql.connect(config);
    const result = await sql.query(querySql);
    const executionTime = Date.now() - startTime;

    const columns = result.recordset.columns ? Object.keys(result.recordset.columns) : [];

    await sql.close();
    console.log(JSON.stringify({
      columns: columns,
      rows: result.recordset,
      rowCount: result.recordset.length,
      executionTime: executionTime
    }));
  } catch (err) {
    console.error(JSON.stringify({
      error: err.message,
      code: err.code || 'QUERY_ERROR',
      executionTime: Date.now() - startTime
    }));
    process.exit(1);
  }
}

main();
