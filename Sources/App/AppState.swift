import SwiftUI
import Combine

class AppState: ObservableObject {
    // Connections
    @Published var connections: [Connection] = []
    @Published var selectedConnection: Connection?

    // UI State
    @Published var showingNewConnection = false
    @Published var showingConnectionEditor = false
    @Published var editingConnection: Connection?

    // Database Explorer
    @Published var databases: [String] = []
    @Published var selectedDatabase: String?
    @Published var isLoadingDatabases = false
    @Published var isLoadingTables = false

    // Database Objects (grouped)
    @Published var databaseObjects: DatabaseObjects?
    @Published var expandedGroups: [String: Bool] = [:]

    // Data Tabs
    @Published var dataTabs: [DataTab] = []
    @Published var selectedDataTabId: UUID?

    // DDL Editor
    @Published var showingDDLEditor = false
    @Published var currentDDLEditorObject: DatabaseObject?
    @Published var currentDDL: String = ""

    // Query
    @Published var currentSQL: String = ""
    @Published var queryResult: QueryResult?
    @Published var queryError: String?
    @Published var isExecutingQuery = false
    @Published var queryHistory: [(id: String, connectionId: String?, sql: String, executedAt: Date)] = []

    // LLM Provider
    @Published var llmProviders: [LLMProvider] = []
    @Published var selectedLLMProvider: LLMProvider?

    // Settings
    @Published var showingSettings = false

    private let storage = StorageService.shared

    init() {
        loadConnections()
        loadQueryHistory()
        loadLLMProviders()
    }

    // MARK: - LLM Providers

    func loadLLMProviders() {
        Task {
            do {
                llmProviders = try await storage.getLLMProviders()

                if let defaultId = try await storage.getDefaultLLMProvider(),
                   let defaultProvider = llmProviders.first(where: { $0.id == defaultId }) {
                    selectedLLMProvider = defaultProvider
                    await LLMService.shared.setProvider(defaultProvider)
                } else if let first = llmProviders.first {
                    selectedLLMProvider = first
                    await LLMService.shared.setProvider(first)
                }
            } catch {
                print("Failed to load LLM providers: \(error)")
            }
        }
    }

    // MARK: - Connections

    func loadConnections() {
        Task {
            do {
                connections = try await storage.getConnections()
            } catch {
                print("Failed to load connections: \(error)")
            }
        }
    }

    func loadQueryHistory() {
        Task {
            do {
                queryHistory = try await storage.getQueryHistory()
            } catch {
                print("Failed to load query history: \(error)")
            }
        }
    }

    func saveConnection(_ connection: Connection) {
        Task {
            do {
                try await storage.saveConnection(connection)
                loadConnections()
            } catch {
                print("Failed to save connection: \(error)")
            }
        }
    }

    func deleteConnection(_ connection: Connection) {
        Task {
            do {
                try await storage.deleteConnection(connection.id)
                loadConnections()
                if selectedConnection?.id == connection.id {
                    selectedConnection = nil
                }
            } catch {
                print("Failed to delete connection: \(error)")
            }
        }
    }

    func connect(_ connection: Connection) {
        selectedConnection = connection
        loadDatabases(for: connection)
    }

    func loadDatabases(for connection: Connection) {
        isLoadingDatabases = true
        Task {
            do {
                databases = try await DatabaseService.shared.listDatabases(connection)
                isLoadingDatabases = false
            } catch {
                databases = []
                isLoadingDatabases = false
                print("Failed to load databases: \(error)")
            }
        }
    }

    func selectDatabase(_ databaseName: String) {
        guard var connection = selectedConnection else { return }
        connection.database = databaseName
        selectedConnection = connection
        selectedDatabase = databaseName
        loadDatabaseObjects(for: connection)
    }

    func loadDatabaseObjects(for connection: Connection) {
        isLoadingTables = true
        Task {
            do {
                databaseObjects = try await DatabaseService.shared.listDatabaseObjects(connection)
                // 默认展开表分组
                expandedGroups = ["tables": true]
                isLoadingTables = false
            } catch {
                databaseObjects = nil
                isLoadingTables = false
                print("Failed to load database objects: \(error)")
            }
        }
    }

    func toggleGroup(_ group: String) {
        expandedGroups[group] = !(expandedGroups[group] ?? false)
    }

    // MARK: - Data Tabs

    func openObjectInTab(_ object: DatabaseObject) {
        // 检查是否已存在
        if let existingTab = dataTabs.first(where: { $0.object.id == object.id }) {
            selectedDataTabId = existingTab.id
            return
        }

        let newTab = DataTab(
            id: UUID(),
            object: object,
            result: nil,
            isLoading: true,
            error: nil,
            filterFields: "",
            sortField: "",
            sortAscending: true
        )

        dataTabs.append(newTab)
        selectedDataTabId = newTab.id

        loadDataForTab(newTab)
    }

    func loadDataForTab(_ tab: DataTab) {
        guard let connection = selectedConnection else { return }

        Task {
            do {
                var sql = tab.object.type == .table || tab.object.type == .view
                    ? "SELECT TOP 500 * FROM [\(tab.object.schema ?? "dbo")].[\(tab.object.name)] WITH (NOLOCK)"
                    : "SELECT TOP 500 * FROM [\(tab.object.schema ?? "dbo")].[\(tab.object.name)]"

                // 添加筛选
                if !tab.filterFields.isEmpty {
                    // 简单筛选，取第一个字段
                    let firstField = tab.filterFields.components(separatedBy: ",").first ?? ""
                    if !firstField.isEmpty {
                        sql += " WHERE [\(firstField)] LIKE '%'"
                    }
                }

                // 添加排序
                if !tab.sortField.isEmpty {
                    sql += " ORDER BY [\(tab.sortField)] \(tab.sortAscending ? "ASC" : "DESC")"
                }

                let result = try await DatabaseService.shared.executeQuery(connection, sql: sql)

                await MainActor.run {
                    if let index = dataTabs.firstIndex(where: { $0.id == tab.id }) {
                        dataTabs[index].result = result
                        dataTabs[index].isLoading = false
                    }
                }
            } catch {
                await MainActor.run {
                    if let index = dataTabs.firstIndex(where: { $0.id == tab.id }) {
                        dataTabs[index].error = error.localizedDescription
                        dataTabs[index].isLoading = false
                    }
                }
            }
        }
    }

    func closeDataTab(_ tabId: UUID) {
        dataTabs.removeAll { $0.id == tabId }
        if selectedDataTabId == tabId {
            selectedDataTabId = dataTabs.last?.id
        }
    }

    func updateDataTabFilter(_ tabId: UUID, filterFields: String) {
        if let index = dataTabs.firstIndex(where: { $0.id == tabId }) {
            dataTabs[index].filterFields = filterFields
            loadDataForTab(dataTabs[index])
        }
    }

    func updateDataTabSort(_ tabId: UUID, sortField: String, ascending: Bool) {
        if let index = dataTabs.firstIndex(where: { $0.id == tabId }) {
            dataTabs[index].sortField = sortField
            dataTabs[index].sortAscending = ascending
            loadDataForTab(dataTabs[index])
        }
    }

    // MARK: - DDL Editor

    func showDDLEditor(_ object: DatabaseObject) {
        currentDDLEditorObject = object
        currentDDL = ""
        showingDDLEditor = true

        guard let connection = selectedConnection else { return }

        Task {
            do {
                let ddl = try await DatabaseService.shared.getDDL(connection, objectType: object.type.rawValue, objectName: object.name, schemaName: object.schema ?? "dbo")
                await MainActor.run {
                    currentDDL = ddl
                }
            } catch {
                await MainActor.run {
                    currentDDL = "-- 错误: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Query

    func executeQuery() {
        guard let connection = selectedConnection, !currentSQL.isEmpty else { return }

        isExecutingQuery = true
        queryError = nil
        queryResult = nil

        Task {
            do {
                queryResult = try await DatabaseService.shared.executeQuery(connection, sql: currentSQL)
                loadQueryHistory()
            } catch {
                queryError = error.localizedDescription
            }
            isExecutingQuery = false
        }
    }
}

// MARK: - Data Tab Model

struct DataTab: Identifiable {
    let id: UUID
    let object: DatabaseObject
    var result: QueryResult?
    var isLoading: Bool
    var error: String?
    var filterFields: String  // 逗号分隔的字段名
    var sortField: String
    var sortAscending: Bool

    var title: String {
        object.name
    }
}
