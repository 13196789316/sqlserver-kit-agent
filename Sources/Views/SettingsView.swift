import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            LLMProvidersView()
                .tabItem {
                    Label("AI Provider", systemImage: "brain")
                }
                .tag(0)

            ConnectionsSettingsView()
                .tabItem {
                    Label("连接", systemImage: "server.rack")
                }
                .tag(1)
        }
        .frame(width: 600, height: 400)
    }
}

struct LLMProvidersView: View {
    @EnvironmentObject var appState: AppState
    @State private var providers: [LLMProvider] = []
    @State private var showingAddProvider = false
    @State private var editingProvider: LLMProvider?

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("LLM Provider 配置")
                    .font(.headline)
                Spacer()
                Button {
                    showingAddProvider = true
                } label: {
                    Label("添加", systemImage: "plus")
                }
            }
            .padding()

            Divider()

            // Provider List
            if providers.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "brain")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    Text("暂无 LLM Provider")
                        .foregroundColor(.secondary)
                    Text("添加 Provider 以启用 AI 辅助功能")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(providers) { provider in
                        LLMProviderRow(
                            provider: provider,
                            isDefault: appState.selectedLLMProvider?.id == provider.id,
                            onSetDefault: {
                                setDefaultProvider(provider)
                            }
                        )
                        .onTapGesture {
                            editingProvider = provider
                        }
                    }
                    .onDelete { indexSet in
                        indexSet.forEach { index in
                            let provider = providers[index]
                            Task {
                                try? await StorageService.shared.deleteLLMProvider(provider.id)
                            }
                        }
                        loadProviders()
                    }
                }
            }

            Divider()

            // Footer
            HStack {
                if let selected = appState.selectedLLMProvider {
                    Label("当前使用: \(selected.name)", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green)
                }
                Spacer()
            }
            .padding()
        }
        .sheet(isPresented: $showingAddProvider) {
            LLMProviderEditorView(provider: nil) { newProvider in
                Task {
                    try? await StorageService.shared.saveLLMProvider(newProvider)
                    loadProviders()
                }
            }
        }
        .sheet(item: $editingProvider) { provider in
            LLMProviderEditorView(provider: provider) { updatedProvider in
                Task {
                    try? await StorageService.shared.saveLLMProvider(updatedProvider)
                    loadProviders()
                }
            }
        }
        .onAppear {
            loadProviders()
        }
    }

    private func loadProviders() {
        Task {
            do {
                providers = try await StorageService.shared.getLLMProviders()
            } catch {
                print("Failed to load providers: \(error)")
            }
        }
    }

    private func setDefaultProvider(_ provider: LLMProvider) {
        Task {
            do {
                try await StorageService.shared.setDefaultLLMProvider(provider.id)
                appState.selectedLLMProvider = provider
                await LLMService.shared.setProvider(provider)
            } catch {
                print("Failed to set default provider: \(error)")
            }
        }
    }
}

struct LLMProviderRow: View {
    @EnvironmentObject var appState: AppState
    let provider: LLMProvider
    let isDefault: Bool
    let onSetDefault: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(provider.name)
                        .fontWeight(.medium)

                    Text(provider.providerType.rawValue)
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.2))
                        .cornerRadius(4)
                }

                Text(provider.baseUrl)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text("模型: \(provider.model)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isDefault {
                Label("默认", systemImage: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.caption)
            } else {
                Button("设为默认") {
                    onSetDefault()
                }
                .buttonStyle(.link)
                .font(.caption)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

struct LLMProviderEditorView: View {
    @Environment(\.dismiss) var dismiss

    let provider: LLMProvider?
    let onSave: (LLMProvider) -> Void

    @State private var name: String = ""
    @State private var providerType: LLMProvider.ProviderType = .openai
    @State private var baseUrl: String = ""
    @State private var apiKey: String = ""
    @State private var model: String = ""

    var isEditing: Bool {
        provider != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("基本信息") {
                    TextField("名称", text: $name)
                        .textFieldStyle(.roundedBorder)
                }

                Section("Provider 类型") {
                    Picker("类型", selection: $providerType) {
                        ForEach(LLMProvider.ProviderType.allCases, id: \.self) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: providerType) { _, newValue in
                        model = newValue.defaultModel
                        updateBaseUrl(for: newValue)
                    }
                }

                Section("API 配置") {
                    TextField("Base URL", text: $baseUrl)
                        .textFieldStyle(.roundedBorder)

                    SecureField("API Key", text: $apiKey)
                        .textFieldStyle(.roundedBorder)

                    TextField("模型", text: $model)
                        .textFieldStyle(.roundedBorder)
                }

                Section {
                    Text("示例 Base URL:")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text(getExampleUrl())
                        .font(.caption)
                        .foregroundColor(.secondary)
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
                    save()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!isFormValid)
            }
            .padding()
        }
        .frame(width: 500, height: 450)
        .onAppear {
            if let provider = provider {
                name = provider.name
                providerType = provider.providerType
                baseUrl = provider.baseUrl
                apiKey = provider.apiKey
                model = provider.model
            } else {
                providerType = .openai
                model = providerType.defaultModel
                updateBaseUrl(for: providerType)
            }
        }
    }

    var isFormValid: Bool {
        !name.isEmpty && !baseUrl.isEmpty && !model.isEmpty
    }

    private func updateBaseUrl(for type: LLMProvider.ProviderType) {
        switch type {
        case .openai:
            if baseUrl.isEmpty || baseUrl.contains("openai") {
                baseUrl = "https://api.openai.com/v1"
            }
        case .anthropic:
            if baseUrl.isEmpty || baseUrl.contains("anthropic") {
                baseUrl = "https://api.anthropic.com/v1"
            }
        case .ollama:
            if baseUrl.isEmpty || baseUrl.contains("ollama") {
                baseUrl = "http://localhost:11434/v1"
            }
        case .custom:
            break
        }
    }

    private func getExampleUrl() -> String {
        switch providerType {
        case .openai:
            return "OpenAI: https://api.openai.com/v1"
        case .anthropic:
            return "Anthropic: https://api.anthropic.com/v1"
        case .ollama:
            return "Ollama: http://localhost:11434/v1"
        case .custom:
            return "自定义 API 地址"
        }
    }

    private func save() {
        let newProvider = LLMProvider(
            id: provider?.id ?? UUID().uuidString,
            name: name,
            baseUrl: baseUrl,
            apiKey: apiKey,
            model: model,
            providerType: providerType,
            createdAt: provider?.createdAt ?? Date(),
            updatedAt: Date()
        )
        onSave(newProvider)
        dismiss()
    }
}

struct ConnectionsSettingsView: View {
    var body: some View {
        VStack {
            Text("连接设置")
                .font(.headline)
            Text("管理预配置的 SQL Server 连接")
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
