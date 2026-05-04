import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            DetailView()
        }
        .overlay(alignment: .top) {
            if appState.showConnectionMessage, let message = appState.connectionMessage {
                ConnectionNotificationBanner(message: message, type: appState.connectionMessageType)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(100)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: appState.showConnectionMessage)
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

struct ConnectionNotificationBanner: View {
    let message: String
    let type: AppState.ConnectionMessageType

    var backgroundColor: Color {
        switch type {
        case .success: return .green
        case .error: return .red
        case .info: return .blue
        }
    }

    var iconName: String {
        switch type {
        case .success: return "checkmark.circle.fill"
        case .error: return "xmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }

    var body: some View {
        HStack {
            Image(systemName: iconName)
            Text(message)
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(backgroundColor)
        .cornerRadius(8)
        .shadow(radius: 4)
        .padding(.top, 8)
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

                if appState.selectedConnection != nil {
                    Button(role: .destructive) {
                        appState.disconnect()
                    } label: {
                        Label("断开连接", systemImage: "xmark.circle")
                    }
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
                    } else if appState.databases.isEmpty && appState.selectedDatabase == nil {
                        Text("无可用数据库")
                            .foregroundColor(.secondary)
                            .font(.caption)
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

            if appState.selectedConnection != nil {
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

    var body: some View {
        VStack(spacing: 0) {
            if appState.connectionGroups.isEmpty {
                // No connections
                VStack(spacing: 16) {
                    Image(systemName: "server.rack")
                        .font(.system(size: 64))
                        .foregroundColor(.secondary)
                    Text("选择一个连接开始")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // Connection Group Tabs
                connectionGroupTabBar

                Divider()

                // Inner tabs (Query, AI, Performance) and Data tabs for selected connection group
                if let selectedGroup = appState.activeConnectionGroup {
                    VStack(spacing: 0) {
                        innerTabBar(for: selectedGroup)

                        Divider()

                        // Content based on selected inner tab
                        innerContent(for: selectedGroup)
                    }
                }
            }
        }
    }

    // MARK: - Connection Group Tab Bar

    var connectionGroupTabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(appState.connectionGroups) { group in
                    Button {
                        appState.selectedConnectionGroupId = group.id
                        appState.selectedConnection = group.connection
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "server.rack")
                                .font(.caption)
                            Text(group.title)
                                .lineLimit(1)
                            Button {
                                appState.closeConnectionGroup(group.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2)
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(appState.selectedConnectionGroupId == group.id ? Color.accentColor.opacity(0.2) : Color.clear)
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Inner Tab Bar (Query, AI, Performance, Data)

    func innerTabBar(for group: ConnectionGroup) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                // Fixed tabs
                Button {
                    appState.selectTab(0)
                } label: {
                    Label("查询", systemImage: "terminal")
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(appState.selectedTab == 0 ? Color(nsColor: .controlBackgroundColor) : Color.clear)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)

                Button {
                    appState.selectTab(1)
                } label: {
                    Label("AI 助手", systemImage: "brain")
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(appState.selectedTab == 1 ? Color(nsColor: .controlBackgroundColor) : Color.clear)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)

                Button {
                    appState.selectTab(2)
                } label: {
                    Label("性能", systemImage: "chart.line.uptrend.xyaxis")
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(appState.selectedTab == 2 ? Color(nsColor: .controlBackgroundColor) : Color.clear)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)

                Divider()
                    .frame(height: 20)
                    .padding(.horizontal, 4)

                // Data tabs for this connection group
                ForEach(group.dataTabs) { tab in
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
            .padding(.vertical, 4)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Inner Content

    @ViewBuilder
    func innerContent(for group: ConnectionGroup) -> some View {
        if appState.selectedDataTabId != nil, let tab = group.dataTabs.first(where: { $0.id == appState.selectedDataTabId }) {
            DataTabView(tab: tab)
        } else if appState.selectedTab == 0 {
            VSplitView {
                QueryEditorView()
                    .frame(minHeight: 200)

                ResultView()
            }
        } else if appState.selectedTab == 1 {
            ChatView()
        } else {
            PerformanceView()
        }
    }
}
