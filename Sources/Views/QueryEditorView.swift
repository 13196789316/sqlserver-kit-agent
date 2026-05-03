import SwiftUI
import AppKit

struct QueryEditorView: View {
    @EnvironmentObject var appState: AppState
    @State private var showingCompletions = false
    @State private var completions: [CompletionItem] = []
    @State private var selectedCompletionIndex = 0
    @State private var completionPosition: CGPoint = .zero

    var body: some View {
        VStack(spacing: 0) {
            EditorToolbar()
            Divider()
            EditorContent(
                showingCompletions: $showingCompletions,
                completions: $completions,
                selectedCompletionIndex: $selectedCompletionIndex,
                completionPosition: $completionPosition
            )
        }
        .onAppear {
            loadTableInfo()
        }
    }

    func loadTableInfo() {
        guard let connection = appState.selectedConnection else { return }

        Task {
            do {
                let tables = try await DatabaseService.shared.listTables(connection)
                SQLCompletionManager.shared.setTables(tables)

                for table in tables.prefix(20) {
                    if let structure = try? await DatabaseService.shared.getTableStructure(connection, table: table.table_name) {
                        SQLCompletionManager.shared.setColumns(for: table.table_name, columns: structure.columns)
                    }
                }
            } catch {
                print("Failed to load table info: \(error)")
            }
        }
    }
}

struct EditorToolbar: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        HStack {
            Button {
                appState.executeQuery()
            } label: {
                HStack {
                    if appState.isExecutingQuery {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Image(systemName: "play.fill")
                    }
                    Text("执行")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(appState.currentSQL.isEmpty || appState.isExecutingQuery || appState.selectedConnection?.database == nil)

            Button {
                appState.currentSQL = ""
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered)
            .disabled(appState.currentSQL.isEmpty)

            Spacer()

            if let connection = appState.selectedConnection {
                Text(connection.database ?? "未选择数据库")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(8)
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

struct EditorContent: View {
    @EnvironmentObject var appState: AppState
    @Binding var showingCompletions: Bool
    @Binding var completions: [CompletionItem]
    @Binding var selectedCompletionIndex: Int
    @Binding var completionPosition: CGPoint

    var body: some View {
        ZStack(alignment: .topLeading) {
            SQLTextEditor(
                text: $appState.currentSQL,
                onTextChange: handleTextChange
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showingCompletions && !completions.isEmpty {
                CompletionPopoverView(
                    completions: completions,
                    selectedIndex: $selectedCompletionIndex,
                    onSelect: { completion in
                        insertCompletion(completion)
                    },
                    onDismiss: {
                        showingCompletions = false
                    }
                )
                .position(completionPosition)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    func handleTextChange(text: String, cursorPosition: Int) {
        let context = SQLParser.shared.parseContext(sql: text, cursorPosition: cursorPosition)

        if context.partialWord.isEmpty {
            showingCompletions = false
            return
        }

        let items = SQLCompletionManager.shared.getCompletions(for: context.partialWord, context: context)

        if items.isEmpty {
            showingCompletions = false
        } else {
            completions = items
            selectedCompletionIndex = 0
            showingCompletions = true
            completionPosition = CGPoint(x: 200, y: 100)
        }
    }

    func insertCompletion(_ completion: CompletionItem) {
        appState.currentSQL += completion.word
        showingCompletions = false
    }
}

// MARK: - SQL Text Editor

struct SQLTextEditor: NSViewRepresentable {
    @Binding var text: String
    var onTextChange: (String, Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView

        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.backgroundColor = .textBackgroundColor
        textView.textColor = .labelColor
        textView.insertionPointColor = .labelColor
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.autoresizingMask = [.width, .height]
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.containerSize = NSSize(width: scrollView.contentSize.width, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true

        if text.isEmpty {
            textView.string = ""
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let textView = scrollView.documentView as! NSTextView
        if textView.string != text {
            let selectedRanges = textView.selectedRanges
            textView.string = text
            textView.selectedRanges = selectedRanges
        }
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: SQLTextEditor

        init(_ parent: SQLTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            let text = textView.string
            let cursorPosition = textView.selectedRange().location

            DispatchQueue.main.async {
                self.parent.text = text
                self.parent.onTextChange(text, cursorPosition)
            }
        }
    }
}

// MARK: - Completion Popover View

struct CompletionPopoverView: View {
    let completions: [CompletionItem]
    @Binding var selectedIndex: Int
    let onSelect: (CompletionItem) -> Void
    let onDismiss: () -> Void

    private let popupHeight: CGFloat = 300
    private let popupWidth: CGFloat = 300

    var body: some View {
        VStack(spacing: 0) {
            CompletionHeader(count: completions.count, onDismiss: onDismiss)
            Divider()
            CompletionList(
                completions: completions,
                selectedIndex: $selectedIndex,
                onSelect: onSelect
            )
        }
        .frame(width: popupWidth, height: min(CGFloat(completions.count) * 32 + 50, popupHeight))
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(8)
        .shadow(color: .black.opacity(0.2), radius: 8)
    }
}

struct CompletionHeader: View {
    let count: Int
    let onDismiss: () -> Void

    var body: some View {
        HStack {
            Text("\(count) 个候选项")
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }
}

struct CompletionList: View {
    let completions: [CompletionItem]
    @Binding var selectedIndex: Int
    let onSelect: (CompletionItem) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(completions.enumerated()), id: \.element.id) { index, completion in
                    CompletionRow(completion: completion, isSelected: index == selectedIndex)
                        .onTapGesture {
                            onSelect(completion)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(index == selectedIndex ? Color.accentColor.opacity(0.2) : Color.clear)

                    if index < completions.count - 1 {
                        Divider()
                    }
                }
            }
        }
    }
}

struct CompletionRow: View {
    let completion: CompletionItem
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 8) {
            CompletionIcon(type: completion.type)
            Text(completion.word)
                .font(.system(.body, design: .monospaced))
                .foregroundColor(isSelected ? .white : .primary)
            Spacer()
            Text(completion.detail)
                .font(.caption)
                .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
        }
    }
}

struct CompletionIcon: View {
    let type: CompletionItem.CompletionType

    var body: some View {
        Text(type.icon)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(iconColor)
            .frame(width: 16, height: 16)
            .background(iconColor.opacity(0.2))
            .cornerRadius(4)
    }

    var iconColor: Color {
        switch type {
        case .keyword: return .blue
        case .function: return .purple
        case .table: return .green
        case .column, .columnPK: return .orange
        case .snippet: return .teal
        }
    }
}
