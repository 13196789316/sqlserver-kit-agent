import SwiftUI

struct ChatView: View {
    @EnvironmentObject var appState: AppState
    @State private var inputText: String = ""
    @State private var messages: [ChatMessageItem] = []
    @State private var isLoading = false
    @State private var pendingConnection: Connection?
    @State private var showingConnectionConfirm = false

    struct ChatMessageItem: Identifiable {
        let id = UUID()
        let role: String  // "user" or "assistant"
        let content: String
        let timestamp: Date
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Label("AI 助手", systemImage: "brain")
                    .font(.headline)

                Spacer()

                if let provider = appState.selectedLLMProvider {
                    Text("使用: \(provider.name)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("未配置 LLM Provider")
                        .font(.caption)
                        .foregroundColor(.orange)
                }

                Button {
                    messages.removeAll()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
            }
            .padding()
            .background(Color(nsColor: .controlBackgroundColor))

            Divider()

            // Messages
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if messages.isEmpty {
                            VStack(spacing: 16) {
                                Image(systemName: "brain.head.profile")
                                    .font(.system(size: 48))
                                    .foregroundColor(.secondary)
                                Text("可以帮我分析 SQL、优化查询、解释表结构")
                                    .foregroundColor(.secondary)
                                Text("或者发送连接信息，自动帮你添加")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 100)
                        }

                        ForEach(messages) { message in
                            ChatMessageRow(message: message)
                                .id(message.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: messages.count) { _, _ in
                    if let lastId = messages.last?.id {
                        withAnimation {
                            proxy.scrollTo(lastId, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            // Input
            HStack(spacing: 12) {
                TextField("输入消息...", text: $inputText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...5)
                    .onSubmit {
                        sendMessage()
                    }

                Button {
                    sendMessage()
                } label: {
                    if isLoading {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                    }
                }
                .disabled(inputText.isEmpty || isLoading || appState.selectedLLMProvider == nil)
            }
            .padding()
        }
        .alert("发现连接信息", isPresented: $showingConnectionConfirm) {
            Button("取消", role: .cancel) { }
            Button("添加连接") {
                if let conn = pendingConnection {
                    appState.saveConnection(conn)
                    appState.loadConnections()
                    addSystemMessage("已添加连接: \(conn.name)")
                }
            }
        } message: {
            if let conn = pendingConnection {
                Text("发现连接配置:\n\(conn.host):\(conn.port)/\(conn.database ?? "master")\n用户: \(conn.username)")
            }
        }
    }

    func sendMessage() {
        guard !inputText.isEmpty else { return }

        let userMessage = inputText
        inputText = ""

        // Add user message
        messages.append(ChatMessageItem(role: "user", content: userMessage, timestamp: Date()))

        // Check if message contains connection info
        if let connection = parseConnectionFromMessage(userMessage) {
            pendingConnection = connection
            showingConnectionConfirm = true
        }

        // Send to LLM
        isLoading = true

        Task {
            do {
                let llmService = LLMService.shared
                let response = try await llmService.chat(messages: messages.map { msg in
                    ChatMessage(role: msg.role, content: msg.content)
                })

                await MainActor.run {
                    messages.append(ChatMessageItem(role: "assistant", content: response, timestamp: Date()))
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    messages.append(ChatMessageItem(role: "assistant", content: "错误: \(error.localizedDescription)", timestamp: Date()))
                    isLoading = false
                }
            }
        }
    }

    func addSystemMessage(_ content: String) {
        messages.append(ChatMessageItem(role: "system", content: content, timestamp: Date()))
    }

    // 尝试从消息中解析连接信息
    func parseConnectionFromMessage(_ message: String) -> Connection? {
        // 常见连接字符串模式
        let patterns = [
            // host:port/database 或 host/database
            #"(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})[|:](\d+)(?:/|/(\w+))?"#,
            #"([\w.-]+)[|:](\d+)(?:/|/(\w+))?"#,
        ]

        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: []),
               let match = regex.firstMatch(in: message, options: [], range: NSRange(message.startIndex..., in: message)) {

                if let hostRange = Range(match.range(at: 1), in: message),
                   let portRange = Range(match.range(at: 2), in: message) {
                    let host = String(message[hostRange])
                    let port = Int(message[portRange]) ?? 1433
                    var database: String? = nil
                    if match.range(at: 3).location != NSNotFound,
                       let dbRange = Range(match.range(at: 3), in: message) {
                        database = String(message[dbRange])
                    }

                    // 尝试提取用户名密码
                    var username = ""
                    var password = ""

                    if let userMatch = message.range(of: #"user[:\s]+(\w+)"#, options: .regularExpression) {
                        username = String(message[userMatch]).replacingOccurrences(of: "user:", with: "").trimmingCharacters(in: .whitespaces)
                    }
                    if let passMatch = message.range(of: #"pass(?:word)?[:\s]+(\S+)"#, options: .regularExpression) {
                        password = String(message[passMatch]).replacingOccurrences(of: "password:", with: "").trimmingCharacters(in: .whitespaces)
                    }

                    // 只有当至少有 host 和 port 时才返回
                    return Connection(
                        name: "AI 添加的连接",
                        host: host,
                        port: port,
                        username: username.isEmpty ? "sa" : username,
                        password: password,
                        database: database
                    )
                }
            }
        }

        return nil
    }
}

struct ChatMessageRow: View {
    let message: ChatView.ChatMessageItem

    var isUser: Bool {
        message.role == "user"
    }

    var isSystem: Bool {
        message.role == "system"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if isUser {
                Spacer()
            }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                if !isSystem {
                    Text(isUser ? "你" : "AI")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Text(message.content)
                    .padding(12)
                    .background(isUser ? Color.blue : (isSystem ? Color.orange.opacity(0.2) : Color(nsColor: .controlBackgroundColor)))
                    .foregroundColor(isUser ? .white : .primary)
                    .cornerRadius(12)
            }

            if !isUser {
                Spacer()
            }
        }
    }
}
