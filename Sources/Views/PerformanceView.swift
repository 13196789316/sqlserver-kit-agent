import SwiftUI
import Charts

struct PerformanceView: View {
    @EnvironmentObject var appState: AppState
    @State private var performanceData: PerformanceData?
    @State private var isLoading = false
    @State private var autoRefresh = false
    @State private var refreshTimer: Timer?
    @State private var selectedMetric = 0

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Label("性能监控", systemImage: "chart.line.uptrend.xyaxis")
                    .font(.headline)

                Spacer()

                Button {
                    loadPerformance()
                } label: {
                    HStack {
                        if isLoading {
                            ProgressView()
                                .scaleEffect(0.7)
                        }
                        Text("刷新")
                    }
                }
                .disabled(isLoading)

                Toggle("自动刷新 (5s)", isOn: $autoRefresh)
                    .toggleStyle(.switch)
                    .onChange(of: autoRefresh) { _, newValue in
                        if newValue {
                            startAutoRefresh()
                        } else {
                            stopAutoRefresh()
                        }
                    }
            }
            .padding()
            .background(Color(nsColor: .controlBackgroundColor))

            Divider()

            if isLoading && performanceData == nil {
                VStack {
                    ProgressView()
                    Text("加载性能数据...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let data = performanceData {
                ScrollView {
                    VStack(spacing: 20) {
                        // 关键指标卡片
                        KeyMetricsSection(data: data)

                        // 等待统计图表
                        WaitStatsSection(data: data)

                        // 连接统计
                        ConnectionsSection(data: data)

                        // 活动查询
                        ActiveQueriesSection(data: data)
                    }
                    .padding()
                }
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    Text("选择一个数据库连接以查看性能指标")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            if appState.selectedConnection?.database != nil {
                loadPerformance()
            }
        }
        .onChange(of: appState.selectedDatabase) { _, newValue in
            if newValue != nil {
                loadPerformance()
            }
        }
    }

    func loadPerformance() {
        guard let connection = appState.selectedConnection else { return }

        isLoading = true
        Task {
            do {
                let result = try await DatabaseService.shared.getPerformanceStats(connection)
                await MainActor.run {
                    performanceData = result
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                }
                print("Failed to load performance: \(error)")
            }
        }
    }

    func startAutoRefresh() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            loadPerformance()
        }
    }

    func stopAutoRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }
}

struct KeyMetricsSection: View {
    let data: PerformanceData

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("关键指标")
                .font(.headline)

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                MetricCard(
                    title: "Batch Requests/sec",
                    value: formatValue(data.batchRequests),
                    icon: "arrow.up.arrow.down",
                    color: .blue
                )

                MetricCard(
                    title: "User Connections",
                    value: formatValue(data.userConnections),
                    icon: "person.2",
                    color: .green
                )

                MetricCard(
                    title: "Page Life Expectancy",
                    value: formatValue(data.pageLifeExpectancy),
                    icon: "clock",
                    color: .orange
                )

                MetricCard(
                    title: "Buffer Cache Hit %",
                    value: String(format: "%.1f%%", data.bufferCacheHitRatio),
                    icon: "memorychip",
                    color: .purple
                )

                MetricCard(
                    title: "SQL Compilations/sec",
                    value: formatValue(data.sqlCompilations),
                    icon: "function",
                    color: .pink
                )

                MetricCard(
                    title: "Deadlocks/sec",
                    value: formatValue(data.deadlocks),
                    icon: "exclamationmark.triangle",
                    color: .red
                )
            }
        }
    }

    func formatValue(_ value: Double) -> String {
        if value >= 1000000 {
            return String(format: "%.1fM", value / 1000000)
        } else if value >= 1000 {
            return String(format: "%.1fK", value / 1000)
        }
        return String(format: "%.0f", value)
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                Spacer()
            }

            Text(value)
                .font(.title2)
                .fontWeight(.bold)

            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(8)
    }
}

struct WaitStatsSection: View {
    let data: PerformanceData

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("等待统计 (Top 10)")
                .font(.headline)

            if data.waitStats.isEmpty {
                Text("无等待统计")
                    .foregroundColor(.secondary)
            } else {
                Chart(data.waitStats.prefix(10), id: \.wait_type) { stat in
                    BarMark(
                        x: .value("Wait Time (ms)", stat.wait_time_ms),
                        y: .value("Wait Type", stat.wait_type)
                    )
                    .foregroundStyle(Color.blue.gradient)
                }
                .frame(height: 300)
                .chartXAxis {
                    AxisMarks(position: .bottom)
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(8)
    }
}

struct ConnectionsSection: View {
    let data: PerformanceData

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("数据库连接")
                .font(.headline)

            if data.connections.isEmpty {
                Text("无活动连接")
                    .foregroundColor(.secondary)
            } else {
                Chart(data.connections.prefix(10), id: \.database_name) { conn in
                    BarMark(
                        x: .value("Connections", conn.connection_count),
                        y: .value("Database", conn.database_name)
                    )
                    .foregroundStyle(Color.green.gradient)
                }
                .frame(height: 200)
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(8)
    }
}

struct ActiveQueriesSection: View {
    let data: PerformanceData

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("活动查询")
                .font(.headline)

            if data.activeQueries.isEmpty {
                Text("无活动查询")
                    .foregroundColor(.secondary)
            } else {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(data.activeQueries.prefix(5), id: \.session_id) { query in
                        HStack {
                            Text("Session \(query.session_id)")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()

                            Text("\(query.cpu_ms) ms")
                                .font(.caption)
                                .foregroundColor(.orange)

                            Text("\(query.elapsed_ms) ms")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }

                        Text(query.query_text)
                            .font(.caption)
                            .foregroundColor(.primary)
                            .lineLimit(2)
                    }
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(8)
    }
}

// MARK: - Data Models

struct PerformanceData {
    var batchRequests: Double = 0
    var bufferCacheHitRatio: Double = 0
    var pageLifeExpectancy: Double = 0
    var userConnections: Double = 0
    var sqlCompilations: Double = 0
    var deadlocks: Double = 0

    var waitStats: [WaitStat] = []
    var connections: [ConnectionStat] = []
    var activeQueries: [ActiveQuery] = []

    struct WaitStat: Identifiable {
        var id: String { wait_type }
        let wait_type: String
        let waiting_tasks_count: Int
        let wait_time_ms: Double
        let signal_wait_time_ms: Double
    }

    struct ConnectionStat: Identifiable {
        var id: String { database_name }
        let database_name: String
        let connection_count: Int
    }

    struct ActiveQuery {
        let session_id: Int
        let status: String
        let cpu_ms: Int
        let elapsed_ms: Int
        let logical_reads: Int
        let query_text: String
    }
}
