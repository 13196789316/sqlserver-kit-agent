import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            DetailView()
        }
        .sheet(isPresented: $appState.showingNewConnection) {
            ConnectionEditorView(connection: nil)
        }
        .sheet(isPresented: $appState.showingConnectionEditor) {
            if let connection = appState.editingConnection {
                ConnectionEditorView(connection: connection)
            }
        }
        .sheet(isPresented: $appState.showingSettings) {
            SettingsView()
        }
        .sheet(isPresented: $appState.showingDDLEditor) {
            DDLEditorView()
        }
    }
}

struct SidebarView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        List {
            Section("连接") {
                ForEach(appState.connections) { connection in
                    ConnectionRowView(connection: connection)
                }
                .onDelete { indexSet in
                    indexSet.forEach { index in
                        appState.deleteConnection(appState.connections[index])
                    }
                }

                Button {
                    appState.showingNewConnection = true
                } label: {
                    Label("新建连接", systemImage: "plus.circle")
                }
            }

            if appState.selectedConnection != nil {
                Section("数据库") {
                    if appState.isLoadingDatabases {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                    } else {
                        ForEach(appState.databases, id: \.self) { database in
                            DatabaseRowView(databaseName: database)
                        }
                    }
                }
            }

            if appState.selectedDatabase != nil {
                Section("对象浏览器") {
                    DatabaseExplorerView()
                        .frame(minHeight: 300)
                }
            }

            if let connection = appState.selectedConnection {
                Section("查询历史") {
                    ForEach(appState.queryHistory.prefix(10), id: \.id) { history in
                        QueryHistoryRowView(history: history)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 250)
    }
}

struct ConnectionRowView: View {
    @EnvironmentObject var appState: AppState
    let connection: Connection

    var isSelected: Bool {
        appState.selectedConnection?.id == connection.id
    }

    var body: some View {
        HStack {
            Image(systemName: "server.rack")
                .foregroundColor(.blue)

            VStack(alignment: .leading) {
                Text(connection.name)
                    .fontWeight(.medium)
                Text(connection.displayString)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isSelected {
                Image(systemName: "checkmark")
                    .foregroundColor(.blue)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            appState.connect(connection)
        }
        .contextMenu {
            Button {
                appState.editingConnection = connection
                appState.showingConnectionEditor = true
            } label: {
                Label("编辑", systemImage: "pencil")
            }

            Button(role: .destructive) {
                appState.deleteConnection(connection)
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }
}

struct DatabaseRowView: View {
    @EnvironmentObject var appState: AppState
    let databaseName: String

    var isSelected: Bool {
        appState.selectedDatabase == databaseName
    }

    var body: some View {
        HStack {
            Image(systemName: "cylinder")
                .foregroundColor(.orange)

            Text(databaseName)
                .font(.system(.body, design: .monospaced))

            Spacer()

            if isSelected {
                Image(systemName: "checkmark")
                    .foregroundColor(.blue)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            appState.selectDatabase(databaseName)
        }
    }
}

struct QueryHistoryRowView: View {
    @EnvironmentObject var appState: AppState
    let history: (id: String, connectionId: String?, sql: String, executedAt: Date)

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(history.sql.prefix(100) + (history.sql.count > 100 ? "..." : ""))
                .font(.system(.caption, design: .monospaced))
                .lineLimit(2)

            Text(history.executedAt, style: .relative)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            appState.currentSQL = history.sql
        }
    }
}

struct DetailView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab = 0

    var body: some View {
        if appState.selectedConnection == nil {
            VStack(spacing: 16) {
                Image(systemName: "server.rack")
                    .font(.system(size: 64))
                    .foregroundColor(.secondary)
                Text("选择一个连接开始")
                    .font(.title2)
                    .foregroundColor(.secondary)
            }
        } else {
            VStack(spacing: 0) {
                // Tab bar
                HStack(spacing: 0) {
                    Button {
                        selectedTab = 0
                    } label: {
                        Label("查询", systemImage: "terminal")
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(selectedTab == 0 ? Color(nsColor: .controlBackgroundColor) : Color.clear)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)

                    Button {
                        selectedTab = 1
                    } label: {
                        Label("AI 助手", systemImage: "brain")
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(selectedTab == 1 ? Color(nsColor: .controlBackgroundColor) : Color.clear)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)

                    Button {
                        selectedTab = 2
                    } label: {
                        Label("性能", systemImage: "chart.line.uptrend.xyaxis")
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(selectedTab == 2 ? Color(nsColor: .controlBackgroundColor) : Color.clear)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)

                    Divider()
                        .frame(height: 20)
                        .padding(.horizontal, 4)

                    // Data tabs
                    ForEach(appState.dataTabs) { tab in
                        Button {
                            appState.selectedDataTabId = tab.id
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: tab.object.type.icon)
                                Text(tab.title)
                                    .lineLimit(1)
                                if tab.isLoading {
                                    ProgressView()
                                        .scaleEffect(0.5)
                                }
                                Button {
                                    appState.closeDataTab(tab.id)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption)
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(appState.selectedDataTabId == tab.id ? Color(nsColor: .controlBackgroundColor) : Color.clear)
                            .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()
                }
                .padding(.horizontal, 8)
                .background(Color(nsColor: .windowBackgroundColor))

                Divider()

                // Content
                if appState.selectedDataTabId != nil, let tab = appState.dataTabs.first(where: { $0.id == appState.selectedDataTabId }) {
                    DataTabView(tab: tab)
                } else if selectedTab == 0 {
                    VSplitView {
                        QueryEditorView()
                            .frame(minHeight: 200)

                        ResultView()
                    }
                } else if selectedTab == 1 {
                    ChatView()
                } else {
                    PerformanceView()
                }
            }
        }
    }
}
