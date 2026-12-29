import AppKit
import WebKit

@main
final class Showcase: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    private var window: NSWindow!
    private var view: WKWebView!
    private let workspace = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    private var selected: URL?
    private let bridge = Bridge(
        root: URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent(),
        python: URL(fileURLWithPath: ProcessInfo.processInfo.environment["DEMO_PYTHON"]!)
    )
    private var key = ProcessInfo.processInfo.environment["AI_API_KEY"] ?? ""
    private let worker = DispatchQueue(label: "demo.gitgen.local", qos: .userInitiated)

    static func main() {
        let app = NSApplication.shared
        let delegate = Showcase()
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        unsetenv("AI_API_KEY")
        let menu = NSMenu()
        let appMenu = NSMenu()
        menu.addItem(withTitle: "ai-gitgen", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "편집")
        menu.addItem(withTitle: "편집", action: nil, keyEquivalent: "").submenu = edit
        for (title, action, shortcut) in [("실행 취소","undo:","z"), ("잘라내기","cut:","x"),
            ("복사","copy:","c"), ("붙여넣기","paste:","v"), ("전체 선택","selectAll:","a")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: shortcut)
        }
        NSApp.mainMenu = menu
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(self, name: "gitgen")
        view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = self
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1280, height: 800)
        let rect = NSRect(x: 0, y: 0, width: min(1360, screen.width - 36), height: min(880, screen.height - 54))
        window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 890, height: 620)
        window.title = "ai-gitgen  /  Codyssey B3-2"
        window.contentView = view
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        let folder = bridge.root.appendingPathComponent("demo")
        view.loadFileURL(folder.appendingPathComponent("Live.html"), allowingReadAccessTo: folder)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let allowed = bridge.root.appendingPathComponent("demo/Live.html").resolvingSymlinksInPath()
        decisionHandler(action.request.url?.resolvingSymlinksInPath().path == allowed.path ? .allow : .cancel)
    }

    private func editKey() {
        let prompt = NSAlert()
        prompt.messageText = "OpenAI API 키"
        prompt.informativeText = "이 창에서만 사용하며 파일에 저장하지 않습니다."
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 340, height: 26))
        field.placeholderString = "AI_API_KEY"
        prompt.accessoryView = field
        prompt.addButton(withTitle: "적용")
        prompt.addButton(withTitle: "취소")
        prompt.addButton(withTitle: "키 지우기")
        prompt.window.initialFirstResponder = field
        switch prompt.runModal() {
        case .alertFirstButtonReturn:
            key = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        case .alertThirdButtonReturn: key = ""
        default: break
        }
        field.stringValue = ""
    }

    private func reply(_ id: Int, _ payload: Data?) {
        let fallback = Data(#"{"error":"Python 또는 저장소 경로를 확인하세요."}"#.utf8)
        let encoded = (payload ?? fallback).base64EncodedString()
        view.evaluateJavaScript("window.receive(\(id), '\(encoded)')", completionHandler: nil)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.webView === view,
              var request = message.body as? [String: Any],
              let id = request.removeValue(forKey: "id") as? Int,
              let action = request["action"] as? String else { return }
        if ["status", "key", "folder", "copy"].contains(action) {
            if action == "key" { editKey() }
            if action == "folder" {
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                panel.message = "신뢰하는 로컬 Git 저장소의 최상위 폴더를 선택하세요."
                if panel.runModal() == .OK { selected = panel.url }
            }
            if action == "copy", let text = request["text"] as? String {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
            let state: [String: Any] = ["key": !key.isEmpty, "repo": (selected ?? workspace).lastPathComponent]
            reply(id, try? JSONSerialization.data(withJSONObject: state))
            return
        }
        guard ["init", "preview", "generate"].contains(action) else { reply(id, nil); return }
        request["_key"] = key
        guard let input = try? JSONSerialization.data(withJSONObject: request) else { reply(id, nil); return }
        let directory = selected ?? workspace
        let engine = bridge
        worker.async {
            let bytes = try? engine.run(input, in: directory)
            DispatchQueue.main.async { self.reply(id, bytes) }
        }
    }
}
