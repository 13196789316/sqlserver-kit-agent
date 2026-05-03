import SwiftUI

struct ResultView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            // Status Bar
            HStack {
                if let result = appState.queryResult {
                    Label("\(result.rowCount) 行", systemImage: "tablecells")
                        .font(.caption)
                    Text("|")
                        .foregroundColor(.secondary)
                    Label("\(result.executionTime) ms", systemImage: "clock")
                        .font(.caption)
                } else if let error = appState.queryError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundColor(.red)
                }

                Spacer()

                if appState.isExecutingQuery {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("执行中...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(nsColor: .controlBackgroundColor))

            Divider()

            // Results
            if let result = appState.queryResult {
                if result.columns.isEmpty {
                    emptyState
                } else {
                    ResultTableView(columns: result.columns, rows: result.rows)
                }
            } else if appState.queryError == nil && !appState.isExecutingQuery {
                emptyState
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "tablecells")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("执行查询以查看结果")
                .font(.body)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ResultTableView: View {
    let columns: [String]
    let rows: [[String: QueryResult.AnyCodable]]

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 0) {
                // Header
                HStack(spacing: 0) {
                    ForEach(columns, id: \.self) { column in
                        Text(column)
                            .font(.system(.caption, design: .monospaced))
                            .fontWeight(.bold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Color(nsColor: .controlBackgroundColor))
                            .frame(minWidth: 100, alignment: .leading)
                    }
                }

                // Rows
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    HStack(spacing: 0) {
                        ForEach(columns, id: \.self) { column in
                            Text(row[column]?.stringValue ?? "")
                                .font(.system(.caption, design: .monospaced))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .frame(minWidth: 100, alignment: .leading)
                                .background(index % 2 == 0 ? Color.clear : Color(nsColor: .controlBackgroundColor).opacity(0.5))
                        }
                    }
                }
            }
        }
    }
}
