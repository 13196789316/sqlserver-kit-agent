import SwiftUI

struct ConnectionEditorView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    let connection: Connection?

    @State private var name: String = ""
    @State private var host: String = ""
    @State private var port: String = "1433"
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var database: String = ""

    @State private var isTestingConnection = false
    @State private var connectionTestResult: ConnectionTestResult?
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var showingDuplicateAlert = false

    enum ConnectionTestResult {
        case success
        case failure(String)
    }

    var isEditing: Bool {
        connection != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("基本信息") {
                    TextField("连接名称", text: $name)
                        .textFieldStyle(.roundedBorder)

                    TextField("主机", text: $host)
                        .textFieldStyle(.roundedBorder)

                    TextField("端口", text: $port)
                        .textFieldStyle(.roundedBorder)

                    TextField("数据库（可选）", text: $database)
                        .textFieldStyle(.roundedBorder)
                }

                Section("认证信息") {
                    TextField("用户名", text: $username)
                        .textFieldStyle(.roundedBorder)

                    SecureField("密码", text: $password)
                        .textFieldStyle(.roundedBorder)
                }

                Section {
                    HStack {
                        Button {
                            testConnection()
                        } label: {
                            HStack {
                                if isTestingConnection {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                }
                                Text("测试连接")
                            }
                        }
                        .disabled(!isFormValid || isTestingConnection)

                        Spacer()

                        if let result = connectionTestResult {
                            switch result {
                            case .success:
                                Label("连接成功", systemImage: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                            case .failure(let message):
                                Label(message, systemImage: "xmark.circle.fill")
                                    .foregroundColor(.red)
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Button("取消") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(isEditing ? "保存" : "添加") {
                    saveConnection()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!isFormValid)
            }
            .padding()
        }
        .frame(width: 500, height: 400)
        .onAppear {
            if let connection = connection {
                name = connection.name
                host = connection.host
                port = String(connection.port)
                username = connection.username
                password = connection.password
                database = connection.database ?? ""
            }
        }
        .alert("错误", isPresented: $showingError) {
            Button("确定", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .alert("连接已存在", isPresented: $showingDuplicateAlert) {
            Button("取消", role: .cancel) { }
            Button("仍要添加") {
                doSave()
            }
        } message: {
            Text("已存在相同的连接配置（主机、端口、用户名、数据库完全相同）。")
        }
    }

    var isFormValid: Bool {
        !name.isEmpty && !host.isEmpty && !port.isEmpty && !username.isEmpty
    }

    func testConnection() {
        isTestingConnection = true
        connectionTestResult = nil

        let testConnection = Connection(
            name: name,
            host: host,
            port: Int(port) ?? 1433,
            username: username,
            password: password,
            database: database.isEmpty ? nil : database
        )

        Task {
            do {
                let success = try await DatabaseService.shared.testConnection(testConnection)
                await MainActor.run {
                    connectionTestResult = success ? .success : .failure("连接失败")
                    isTestingConnection = false
                }
            } catch {
                await MainActor.run {
                    connectionTestResult = .failure(error.localizedDescription)
                    isTestingConnection = false
                }
            }
        }
    }

    func saveConnection() {
        // 检查是否已存在完全相同的连接
        let existingConnection = appState.connections.first { conn in
            conn.host == host &&
            conn.port == (Int(port) ?? 1433) &&
            conn.username == username &&
            conn.database == (database.isEmpty ? nil : database)
        }

        // 如果是编辑现有连接且没有变化，也视为不重复
        if let existing = existingConnection,
           !(isEditing && existing.id == connection?.id) {
            showingDuplicateAlert = true
            return
        }

        doSave()
    }

    func doSave() {
        let newConnection = Connection(
            id: connection?.id ?? UUID().uuidString,
            name: name,
            host: host,
            port: Int(port) ?? 1433,
            username: username,
            password: password,
            database: database.isEmpty ? nil : database,
            createdAt: connection?.createdAt ?? Date(),
            updatedAt: Date()
        )

        appState.saveConnection(newConnection)
        appState.loadConnections()  // 刷新列表
        dismiss()
    }
}
