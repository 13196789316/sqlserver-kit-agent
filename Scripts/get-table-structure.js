#!/usr/bin/env node
/**
 * 获取表结构信息
 * 用法: node get-table-structure.js <host> <port> <username> <password> <database> <table>
 */

const sql = require('mssql');

const args = process.argv.slice(2);
if (args.length < 6) {
  console.error(JSON.stringify({ error: 'Usage: node get-table-structure.js <host> <port> <username> <password> <database> <table>' }));
  process.exit(1);
}

const [host, port, username, password, database, table] = args;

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

    // 获取列信息
    const columnsResult = await sql.query`
      SELECT
        c.COLUMN_NAME,
        c.DATA_TYPE,
        c.CHARACTER_MAXIMUM_LENGTH,
        c.NUMERIC_PRECISION,
        c.NUMERIC_SCALE,
        c.IS_NULLABLE,
        c.COLUMN_DEFAULT,
        CASE WHEN pk.COLUMN_NAME IS NOT NULL THEN 'YES' ELSE 'NO' END AS is_primary_key
      FROM INFORMATION_SCHEMA.COLUMNS c
      LEFT JOIN (
        SELECT ku.COLUMN_NAME
        FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
        JOIN INFORMATION_SCHEMA.KEY_COLUMN_USAGE ku
          ON tc.CONSTRAINT_NAME = ku.CONSTRAINT_NAME
        WHERE tc.CONSTRAINT_TYPE = 'PRIMARY KEY'
          AND ku.TABLE_NAME = ${table}
      ) pk ON c.COLUMN_NAME = pk.COLUMN_NAME
      WHERE c.TABLE_NAME = ${table}
      ORDER BY c.ORDINAL_POSITION
    `;

    // 获取索引信息
    const indexesResult = await sql.query`
      SELECT
        i.name AS index_name,
        i.type_desc,
        i.is_primary_key,
        i.is_unique,
        STRING_AGG(c.name, ', ') WITHIN GROUP (ORDER BY ic.key_ordinal) AS columns
      FROM sys.indexes i
      INNER JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
      INNER JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
      WHERE OBJECT_NAME(i.object_id) = ${table}
      GROUP BY i.name, i.type_desc, i.is_primary_key, i.is_unique
    `;

    await sql.close();

    console.log(JSON.stringify({
      columns: columnsResult.recordset,
      indexes: indexesResult.recordset
    }));
  } catch (err) {
    console.error(JSON.stringify({ error: err.message }));
    process.exit(1);
  }
}

main();
