# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概述

SQLServerKit 是一个 macOS SQL Server 客户端应用，使用 Swift 构建 UI，Node.js 脚本处理 SQL Server 数据库通信。

## 项目结构

```
├── SQLServerKit.xcodeproj/     # Xcode 项目文件
├── Sources/
│   ├── Models/                  # Swift 数据模型
│   │   ├── Connection.swift     # 连接配置模型
│   │   ├── QueryResult.swift    # 查询结果模型
│   │   └── DatabaseObject.swift # 数据库对象模型（表、视图、存储过程等）
│   └── Resources/               # 应用资源（Assets、Info.plist）
└── Scripts/                     # Node.js SQL Server 交互脚本
    ├── test-connection.js       # 测试连接
    ├── list-databases.js         # 列出所有数据库
    ├── list-tables.js           # 列出数据库中的表
    ├── execute-query.js          # 执行 SQL 查询（只读，已阻止危险操作）
    ├── get-table-structure.js    # 获取表结构（列、索引）
    └── get-table-stats.js         # 获取表统计信息（行数）
```

## 常用命令

### Xcode 项目
- **打开项目**: `open SQLServerKit.xcodeproj`
- **构建**: 通过 Xcode UI 或 `xcodebuild -project SQLServerKit.xcodeproj -scheme SQLServerKit build`

### Node.js 脚本
Node.js 脚本依赖 `mssql` 包（位于 `Scripts/node_modules/`），使用时通过 `node Scripts/<script-name>.js` 调用。

**连接参数格式**: `<host> <port> <username> <password> [database] [additional-args]`

```bash
# 测试连接
node Scripts/test-connection.js <host> 1433 <username> <password> <database>

# 列出所有数据库
node Scripts/list-databases.js <host> 1433 <username> <password>

# 列出数据库中的表
node Scripts/list-tables.js <host> 1433 <username> <password> <database>

# 执行查询（只读）
node Scripts/execute-query.js <host> 1433 <username> <password> <database> "<sql>"

# 获取表结构
node Scripts/get-table-structure.js <host> 1433 <username> <password> <database> <table>

# 获取表统计
node Scripts/get-table-stats.js <host> 1433 <username> <password> <database>
```

## 架构要点

### Swift ↔ Node.js 通信
Swift 代码通过 `Process` 调用 Node.js 脚本，传入连接参数。脚本返回 JSON 格式结果，Swift 解析后用于 UI 展示。

### 安全设计
- `execute-query.js` 阻止写操作（INSERT/UPDATE/DELETE/DROP 等）
- 连接凭据通过命令行参数传递

### 数据模型
- `Connection`: 保存连接配置，含 host、port、username、password、database
- `QueryResult`: 查询结果，支持多类型（String/Int/Double/Bool/NULL）
- `DatabaseObject`: 表/视图/存储过程/函数的元数据
- `TableStructure`: 包含 `ColumnInfo` 和 `IndexInfo`
