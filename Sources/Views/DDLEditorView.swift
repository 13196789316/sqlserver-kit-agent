import SwiftUI

struct DDLEditorView: View {
    @EnvironmentObject var appState: AppState
    @State private var editedDDL: String = ""
    @State private var isSaving = false
    @State private var showingSaveConfirmation = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading) {
                    Text("DDL 编辑器")
                        .font(.headline)
                    if let object = appState.currentDDLEditorObject {
                        Text("\(object.type.displayName): \(object.schema ?? "dbo").\(object.name)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Button {
                    editedDDL = appState.currentDDL
                    showingSaveConfirmation = true
                } label: {
                    Label("保存", systemImage: "square.and.arrow.down")
                }
                .disabled(appState.currentDDLEditorObject == nil || appState.currentDDLEditorObject?.type == .view)

                Button {
                    appState.showingDDLEditor = false
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
            }
            .padding()
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // DDL Content
            if appState.currentDDL.isEmpty && appState.currentDDLEditorObject != nil {
                VStack {
                    ProgressView()
                    Text("加载 DDL...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TextEditor(text: $editedDDL)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            editedDDL = appState.currentDDL
        }
        .onChange(of: appState.currentDDL) { _, newValue in
            editedDDL = newValue
        }
        .alert("DDL 已保存", isPresented: $showingSaveConfirmation) {
            Button("确定", role: .cancel) { }
        } message: {
            Text("DDL 保存功能需要在后续版本实现 ALTER 语句生成")
        }
    }
}

extension DatabaseObject.ObjectType {
    var displayName: String {
        switch self {
        case .table: return "表"
        case .view: return "视图"
        case .storedProcedure: return "存储过程"
        case .function: return "函数"
        }
    }
}
