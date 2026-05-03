import SwiftUI

struct DatabaseExplorerView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("数据库对象")
                    .font(.headline)
                Spacer()

                if appState.isLoadingTables {
                    ProgressView()
                        .scaleEffect(0.7)
                }
            }
            .padding()

            Divider()

            // Objects List with Groups
            if appState.databaseObjects == nil && !appState.isLoadingTables {
                VStack(spacing: 12) {
                    Image(systemName: "cylinder")
                        .font(.system(size: 36))
                        .foregroundColor(.secondary)
                    Text("选择一个数据库查看对象")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let objects = appState.databaseObjects {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        // Tables Group
                        ObjectGroupView(
                            title: "表",
                            icon: "tablecells",
                            iconColor: .blue,
                            objects: objects.tables,
                            isExpanded: appState.expandedGroups["tables"] ?? false,
                            onToggle: {
                                appState.toggleGroup("tables")
                            }
                        )

                        // Views Group
                        ObjectGroupView(
                            title: "视图",
                            icon: "eye",
                            iconColor: .purple,
                            objects: objects.views,
                            isExpanded: appState.expandedGroups["views"] ?? false,
                            onToggle: {
                                appState.toggleGroup("views")
                            }
                        )

                        // Procedures Group
                        ObjectGroupView(
                            title: "存储过程",
                            icon: "function",
                            iconColor: .orange,
                            objects: objects.procedures,
                            isExpanded: appState.expandedGroups["procedures"] ?? false,
                            onToggle: {
                                appState.toggleGroup("procedures")
                            }
                        )

                        // Functions Group
                        ObjectGroupView(
                            title: "函数",
                            icon: "function",
                            iconColor: .green,
                            objects: objects.functions,
                            isExpanded: appState.expandedGroups["functions"] ?? false,
                            onToggle: {
                                appState.toggleGroup("functions")
                            }
                        )
                    }
                    .padding()
                }
            }
        }
        .frame(minWidth: 250)
    }
}

struct ObjectGroupView: View {
    let title: String
    let icon: String
    let iconColor: Color
    let objects: [DatabaseObject]
    let isExpanded: Bool
    let onToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Group Header
            HStack {
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(width: 16)

                Image(systemName: icon)
                    .foregroundColor(iconColor)

                Text("\(title) (\(objects.count))")
                    .font(.subheadline)
                    .fontWeight(.medium)

                Spacer()
            }
            .contentShape(Rectangle())
            .onTapGesture {
                onToggle()
            }

            // Group Items
            if isExpanded {
                ForEach(objects) { object in
                    ObjectRowView(object: object)
                }
            }
        }
    }
}

struct ObjectRowView: View {
    @EnvironmentObject var appState: AppState
    let object: DatabaseObject

    var body: some View {
        HStack {
            Image(systemName: object.type.icon)
                .foregroundColor(iconColor)
                .font(.caption)
                .frame(width: 20)

            Text(object.name)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(1)

            Spacer()
        }
        .padding(.leading, 28)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            handleDoubleClick()
        }
        .contextMenu {
            Button {
                appState.openObjectInTab(object)
            } label: {
                Label("在新标签页打开", systemImage: "doc.badge.plus")
            }

            Button {
                appState.showDDLEditor(object)
            } label: {
                Label("查看/编辑 DDL", systemImage: "doc.text")
            }
        }
    }

    var iconColor: Color {
        switch object.type {
        case .table: return .blue
        case .view: return .purple
        case .storedProcedure: return .orange
        case .function: return .green
        }
    }

    func handleDoubleClick() {
        switch object.type {
        case .table, .view:
            appState.openObjectInTab(object)
        case .storedProcedure, .function:
            appState.showDDLEditor(object)
        }
    }
}
