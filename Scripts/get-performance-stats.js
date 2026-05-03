#!/usr/bin/env node
/**
 * 获取 SQL Server 性能指标
 * 用法: node get-performance-stats.js <host> <port> <username> <password> <database>
 */

const sql = require('mssql');

const args = process.argv.slice(2);
if (args.length < 5) {
  console.error(JSON.stringify({ error: 'Usage: node get-performance-stats.js <host> <port> <username> <password> <database>' }));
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

    // 1. 基本性能指标
    const performanceResult = await sql.query`
      SELECT
        object_name,
        counter_name,
        cntr_value
      FROM sys.dm_os_performance_counters
      WHERE object_name LIKE '%SQLServer:%'
        AND counter_name IN (
          'Batch Requests/sec',
          'Buffer cache hit ratio',
          'Page life expectancy',
          'User Connections',
          'Total Server Memory (KB)',
          'Target Server Memory (KB)',
          'Lock Requests/sec',
          'Number of Deadlocks/sec',
          'SQL Compilations/sec',
          'SQL Re-Compilations/sec'
        )
    `;

    // 2. 等待统计
    const waitStatsResult = await sql.query`
      SELECT TOP 10
        wait_type,
        waiting_tasks_count,
        wait_time_ms,
        signal_wait_time_ms
      FROM sys.dm_os_wait_stats
      WHERE wait_time_ms > 0
      ORDER BY wait_time_ms DESC
    `;

    // 3. CPU 和内存信息
    const sysInfoResult = await sql.query`
      SELECT
        cpu_count,
        hyperthread_ratio,
        physical_memory_kb / 1024 AS physical_memory_mb,
        committed_kb / 1024 AS committed_memory_mb,
        committed_target_kb / 1024 AS target_memory_mb
      FROM sys.dm_os_sys_info
    `;

    // 4. 当前连接数
    const connectionsResult = await sql.query`
      SELECT
        DB_NAME(dbid) AS database_name,
        COUNT(*) AS connection_count
      FROM sys.sysprocesses
      WHERE dbid > 0
      GROUP BY dbid
    `;

    // 5. 活动查询
    const activeQueriesResult = await sql.query`
      SELECT TOP 10
        r.session_id,
        r.status,
        r.cpu_time AS cpu_ms,
        r.total_elapsed_time AS elapsed_ms,
        r.logical_reads,
        SUBSTRING(t.text, 1, 100) AS query_text
      FROM sys.dm_exec_requests r
      CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
      WHERE r.status = 'running'
      ORDER BY r.cpu_time DESC
    `;

    await sql.close();

    console.log(JSON.stringify({
      performance: performanceResult.recordset,
      waitStats: waitStatsResult.recordset,
      sysInfo: sysInfoResult.recordset,
      connections: connectionsResult.recordset,
      activeQueries: activeQueriesResult.recordset
    }));
  } catch (err) {
    console.error(JSON.stringify({ error: err.message }));
    process.exit(1);
  }
}

main();
