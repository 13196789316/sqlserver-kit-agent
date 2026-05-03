#!/usr/bin/env node
/**
 * 获取数据库所有对象（表、视图、存储过程、函数）
 * 用法: node list-db-objects.js <host> <port> <username> <password> <database>
 */

const sql = require('mssql');

const args = process.argv.slice(2);
if (args.length < 5) {
  console.error(JSON.stringify({ error: 'Usage: node list-db-objects.js <host> <port> <username> <password> <database>' }));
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

    // 获取表
    const tablesResult = await sql.query`
      SELECT
        TABLE_SCHEMA AS schema_name,
        TABLE_NAME AS object_name,
        'TABLE' AS object_type
      FROM INFORMATION_SCHEMA.Tables
      WHERE TABLE_TYPE = 'BASE TABLE'
      ORDER BY TABLE_SCHEMA, TABLE_NAME
    `;

    // 获取视图
    const viewsResult = await sql.query`
      SELECT
        TABLE_SCHEMA AS schema_name,
        TABLE_NAME AS object_name,
        'VIEW' AS object_type
      FROM INFORMATION_SCHEMA.Views
      ORDER BY TABLE_SCHEMA, TABLE_NAME
    `;

    // 获取存储过程
    const proceduresResult = await sql.query`
      SELECT
        ROUTINE_SCHEMA AS schema_name,
        ROUTINE_NAME AS object_name,
        'PROCEDURE' AS object_type
      FROM INFORMATION_SCHEMA.ROUTINES
      WHERE ROUTINE_TYPE = 'PROCEDURE'
      ORDER BY ROUTINE_SCHEMA, ROUTINE_NAME
    `;

    // 获取函数
    const functionsResult = await sql.query`
      SELECT
        ROUTINE_SCHEMA AS schema_name,
        ROUTINE_NAME AS object_name,
        'FUNCTION' AS object_type
      FROM INFORMATION_SCHEMA.ROUTINES
      WHERE ROUTINE_TYPE = 'FUNCTION'
      ORDER BY ROUTINE_SCHEMA, ROUTINE_NAME
    `;

    await sql.close();

    console.log(JSON.stringify({
      tables: tablesResult.recordset,
      views: viewsResult.recordset,
      procedures: proceduresResult.recordset,
      functions: functionsResult.recordset
    }));
  } catch (err) {
    console.error(JSON.stringify({ error: err.message }));
    process.exit(1);
  }
}

main();
