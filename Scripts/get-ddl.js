#!/usr/bin/env node
/**
 * 获取对象 DDL（表、视图、存储过程、函数的定义）
 * 用法: node get-ddl.js <host> <port> <username> <password> <database> <object_type> <object_name> <schema_name>
 */

const sql = require('mssql');

const args = process.argv.slice(2);
if (args.length < 8) {
  console.error(JSON.stringify({ error: 'Usage: node get-ddl.js <host> <port> <username> <password> <database> <object_type> <object_name> <schema_name>' }));
  process.exit(1);
}

const [host, port, username, password, database, objectType, objectName, schemaName] = args;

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

    let ddl = '';

    if (objectType === 'TABLE' || objectType === 'VIEW') {
      // 获取表或视图的 DDL
      const result = await sql.query`
        SELECT
          OBJECT_DEFINITION(OBJECT_ID(${schemaName + '.' + objectName})) AS definition
      `;
      ddl = result.recordset[0]?.definition || '';

      if (!ddl) {
        // 尝试生成简单的 CREATE TABLE DDL
        const columnsResult = await sql.query`
          SELECT
            c.COLUMN_NAME,
            c.DATA_TYPE,
            c.CHARACTER_MAXIMUM_LENGTH,
            c.NUMERIC_PRECISION,
            c.NUMERIC_SCALE,
            c.IS_NULLABLE,
            CASE WHEN pk.COLUMN_NAME IS NOT NULL THEN 'PRIMARY KEY' ELSE '' END AS constraint
          FROM INFORMATION_SCHEMA.COLUMNS c
          LEFT JOIN (
            SELECT ku.COLUMN_NAME
            FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
            JOIN INFORMATION_SCHEMA.KEY_COLUMN_USAGE ku
              ON tc.CONSTRAINT_NAME = ku.CONSTRAINT_NAME
            WHERE tc.CONSTRAINT_TYPE = 'PRIMARY KEY'
              AND tc.TABLE_NAME = ${objectName}
              AND tc.TABLE_SCHEMA = ${schemaName}
          ) pk ON c.COLUMN_NAME = pk.COLUMN_NAME
          WHERE c.TABLE_NAME = ${objectName}
            AND c.TABLE_SCHEMA = ${schemaName}
          ORDER BY c.ORDINAL_POSITION
        `;

        if (objectType === 'TABLE') {
          ddl = generateCreateTableDDL(objectName, schemaName, columnsResult.recordset);
        } else {
          ddl = '-- 无法获取视图定义，请手动创建\nCREATE VIEW ' + schemaName + '.' + objectName + ' AS\n-- 在此处添加视图定义';
        }
      }
    } else if (objectType === 'PROCEDURE') {
      // 获取存储过程定义
      const result = await sql.query`
        SELECT OBJECT_DEFINITION(OBJECT_ID(${schemaName + '.' + objectName})) AS definition
      `;
      ddl = result.recordset[0]?.definition || '';
    } else if (objectType === 'FUNCTION') {
      // 获取函数定义
      const result = await sql.query`
        SELECT OBJECT_DEFINITION(OBJECT_ID(${schemaName + '.' + objectName})) AS definition
      `;
      ddl = result.recordset[0]?.definition || '';
    }

    await sql.close();
    console.log(JSON.stringify({ ddl: ddl }));
  } catch (err) {
    console.error(JSON.stringify({ error: err.message }));
    process.exit(1);
  }
}

function generateCreateTableDDL(tableName, schemaName, columns) {
  let ddl = `CREATE TABLE [${schemaName}].[${tableName}] (\n`;

  const columnDefs = columns.map(col => {
    let colDef = `  [${col.COLUMN_NAME}] ${col.DATA_TYPE}`;

    if (col.CHARACTER_MAXIMUM_LENGTH) {
      colDef += `(${col.CHARACTER_MAXIMUM_LENGTH})`;
    } else if (col.NUMERIC_PRECISION !== null && col.NUMERIC_SCALE !== null) {
      colDef += `(${col.NUMERIC_PRECISION},${col.NUMERIC_SCALE})`;
    }

    colDef += col.IS_NULLABLE === 'NO' ? ' NOT NULL' : ' NULL';

    if (col.constraint) {
      colDef += ' ' + col.constraint;
    }

    return colDef;
  });

  ddl += columnDefs.join(',\n');
  ddl += '\n)';

  return ddl;
}

main();
