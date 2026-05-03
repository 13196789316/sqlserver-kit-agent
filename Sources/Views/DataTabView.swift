import SwiftUI

struct DataTabView: View {
    @EnvironmentObject var appState: AppState
    let tab: DataTab

    var body: some View {
        VStack(spacing: 0) {
            DataTabToolbar(tab: tab)
            Divider()
            DataTabFilterBar(tab: tab)
            Divider()
            DataTabContent(tab: tab)
        }
    }
}

struct DataTabToolbar: View {
    let tab: DataTab

    var body: some View {
        HStack {
            Text(tab.title)
                .font(.headline)

            Spacer()

            if tab.isLoading {
                ProgressView()
                    .scaleEffect(0.7)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(NSColor.controlBackgroundColor))
    }
}

struct DataTabFilterBar: View {
    @EnvironmentObject var appState: AppState
    let tab: DataTab

    var body: some View {
        HStack {
            FilterFieldsView(tab: tab)
            Divider().frame(height: 20)
            SortFieldsView(tab: tab)
            Spacer()
            RowCountView(tab: tab)
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(Color(NSColor.controlBackgroundColor))
    }
}

struct FilterFieldsView: View {
    @EnvironmentObject var appState: AppState
    let tab: DataTab

    var body: some View {
        HStack {
            Text("筛选字段:")
                .font(.caption)
            TextField("字段名(逗号分隔)", text: Binding(
                get: { tab.filterFields },
                set: { appState.updateDataTabFilter(tab.id, filterFields: $0) }
            ))
            .textFieldStyle(.roundedBorder)
            .frame(width: 150)
        }
    }
}

struct SortFieldsView: View {
    @EnvironmentObject var appState: AppState
    let tab: DataTab

    var body: some View {
        HStack {
            Text("排序字段:")
                .font(.caption)
            Picker("", selection: Binding(
                get: { tab.sortField },
                set: { appState.updateDataTabSort(tab.id, sortField: $0, ascending: tab.sortAscending) }
            )) {
                Text("无").tag("")
                ForEach(resultColumns, id: \.self) { col in
                    Text(col).tag(col)
                }
            }
            .frame(width: 120)

            Button {
                appState.updateDataTabSort(tab.id, sortField: tab.sortField, ascending: !tab.sortAscending)
            } label: {
                Image(systemName: tab.sortAscending ? "arrow.up" : "arrow.down")
            }
            .buttonStyle(.borderless)
        }
    }

    private var resultColumns: [String] {
        tab.result?.columns ?? []
    }
}

struct RowCountView: View {
    let tab: DataTab

    var body: some View {
        if let result = tab.result {
            Text("\(result.rowCount) 行")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

struct DataTabContent: View {
    let tab: DataTab

    var body: some View {
        if let error = tab.error {
            ErrorView(message: error)
        } else if let result = tab.result {
            DataTableView(result: result)
        } else if tab.isLoading {
            LoadingView()
        } else {
            EmptyDataView()
        }
    }
}

struct ErrorView: View {
    let message: String

    var body: some View {
        VStack {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundColor(.red)
            Text(message)
                .foregroundColor(.red)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct LoadingView: View {
    var body: some View {
        VStack {
            ProgressView()
            Text("加载中...")
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EmptyDataView: View {
    var body: some View {
        VStack {
            Image(systemName: "tablecells")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text("无数据")
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct DataTableView: View {
    let result: QueryResult

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 0) {
                DataTableHeader(columns: result.columns)
                DataTableRows(result: result)
            }
        }
    }
}

struct DataTableHeader: View {
    let columns: [String]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(columns, id: \.self) { col in
                Text(col)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .frame(minWidth: 100, alignment: .leading)
                    .background(Color(NSColor.headerColor))
            }
        }
    }
}

struct DataTableRows: View {
    let result: QueryResult

    var body: some View {
        ForEach(Array(result.rows.enumerated()), id: \.offset) { index, row in
            DataTableRow(row: row, columns: result.columns, index: index)
        }
    }
}

struct DataTableRow: View {
    let row: [String: QueryResult.AnyCodable]
    let columns: [String]
    let index: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(columns, id: \.self) { col in
                Text(formatValue(row[col]))
                    .font(.system(.caption, design: .monospaced))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .frame(minWidth: 100, alignment: .leading)
                    .background(rowBackground)
            }
        }
    }

    private var rowBackground: Color {
        index % 2 == 0 ? Color.clear : Color(NSColor.alternatingContentBackgroundColors[0]).opacity(0.5)
    }

    private func formatValue(_ value: QueryResult.AnyCodable?) -> String {
        guard let value = value else { return "NULL" }
        return value.stringValue
    }
}
