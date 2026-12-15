// PopSelection 1.3 • Codex • macOS 27 selection assistant. See README.md.
import AppKit
import SwiftUI
typealias ViewState<T> = SwiftUI.State<T>
import ApplicationServices

enum Tool: String, CaseIterable, Identifiable {
    case copy, eudic, search, translate, scholar, clean, upper, lower, link, title, squash, wiki, github
    var id: String { rawValue }
    var info: (String,String,String) {
        switch self {
        case .title: return ("单词首字母大写","textformat","转换后复制")
        case .squash: return ("去除空白","scissors","删除所有空格、制表符和换行后复制")
        case .wiki: return ("维基百科","globe.asia.australia","在中文维基百科搜索")
        case .github: return ("GitHub","chevron.left.forwardslash.chevron.right","在 GitHub 搜索")
        case .copy: return ("复制","doc.on.doc","复制原文")
        case .eudic: return ("欧路","book.closed","在欧路词典中查询选文")
        case .search: return ("搜索","magnifyingglass","用所选搜索引擎查询")
        case .translate: return ("翻译","translate","在 Google 翻译中打开，中英自动切换")
        case .scholar: return ("学术","graduationcap","在 Google 学术搜索中查询")
        case .clean: return ("合并行","text.alignleft","合并 PDF 断行后复制，保留空行分段")
        case .upper: return ("大写","textformat.size.larger","转为大写后复制")
        case .lower: return ("小写","textformat.size.smaller","转为小写后复制")
        case .link: return ("打开","arrow.up.right.square","打开选中的 HTTP 或 HTTPS 链接")
        }
    }
    var initial: Bool { ![.upper,.lower,.title,.squash,.wiki,.github].contains(self) }
    func output(_ s:String) -> String? {
        switch self {
        case .copy: return s
        case .upper: return s.uppercased()
        case .title: return s.capitalized
        case .squash: return s.filter{!$0.isWhitespace}
        case .lower: return s.lowercased()
        case .clean:
            let lines = s.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n")
            return lines.replacingOccurrences(of:"[ \\t]*\\n(?:[ \\t]*\\n)+[ \\t]*",with:"\n\n",options:.regularExpression)
                .replacingOccurrences(of:"(?<!\\n)[ \\t]*\\n(?!\\n)[ \\t]*",with:" ",options:.regularExpression)
                .trimmingCharacters(in:.whitespacesAndNewlines)
        default: return nil
        }
    }
    func url(_ text:String, engine:String) -> URL? {
        let s = text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !s.isEmpty, s.utf8.count <= 6000 else { return nil }
        let base:String
        switch self {
        case .link:
            guard s.rangeOfCharacter(from:.whitespacesAndNewlines) == nil, let u = URL(string:s),
                  ["https","http"].contains(u.scheme?.lowercased() ?? ""), u.host?.isEmpty == false,
                  u.user == nil, u.password == nil else { return nil }
            return u
        case .eudic:
            guard s.count <= 256 else { return nil }
            base = "eudic://dict/"
        case .search: base = (["Bing":"https://www.bing.com/search?q=","百度":"https://www.baidu.com/s?wd="][engine] ?? "https://www.google.com/search?q=")
        case .wiki: base = "https://zh.wikipedia.org/w/index.php?search="
        case .github: base = "https://github.com/search?q="
        case .scholar: base = "https://scholar.google.com/scholar?q="
        case .translate:
            let lang = s.range(of:"\\p{Han}",options:.regularExpression) == nil ? "zh-CN" : "en"
            base = "https://translate.google.com/?sl=auto&tl=\(lang)&text="
        default: return nil
        }
        let escaped = s.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? ""
        return URL(string:base + escaped)
    }
}

func drawIcons(_ path:String) throws {
    try FileManager.default.createDirectory(atPath:path,withIntermediateDirectories:true)
    for size in [16,32,128,256,512] {
        for scale in [1,2] {
            let n = size*scale
            let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
            let ctx = NSGraphicsContext.current!.cgContext
            ctx.scaleBy(x:CGFloat(n)/100,y:CGFloat(n)/100)
            let bg = NSBezierPath(roundedRect:NSRect(x:8,y:8,width:84,height:84),xRadius:20,yRadius:20)
            NSGradient(starting:NSColor(srgbRed:0.29,green:0.87,blue:1,alpha:1),ending:NSColor(srgbRed:0.19,green:0.17,blue:0.84,alpha:1))!.draw(in:bg,angle:-62)
            NSColor.white.withAlphaComponent(0.28).setFill()
            NSBezierPath(roundedRect:NSRect(x:27,y:31,width:47,height:38),xRadius:6,yRadius:6).fill()
            NSColor.white.setStroke()
            let p = NSBezierPath()
            p.lineWidth=5
            p.lineCapStyle = .round
            for x in [31,69] {
                p.move(to:.init(x:x,y:26)); p.line(to:.init(x:x,y:74))
                for y in [26,74] { p.move(to:.init(x:x-5,y:y)); p.line(to:.init(x:x+5,y:y)) }
            }
            p.stroke()
            NSColor.white.setFill()
            for y in [44,55] { NSBezierPath(roundedRect:.init(x:39,y:y,width:22,height:4),xRadius:2,yRadius:2).fill() }
            NSGraphicsContext.restoreGraphicsState()
            let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x":"") + ".png"
            try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path).appendingPathComponent(name))
        }
    }
}

final class Model: ObservableObject {
    @Published var trusted = AXIsProcessTrusted()
    @Published var enabled = !UserDefaults.standard.bool(forKey:"paused") {
        didSet { UserDefaults.standard.set(!enabled,forKey:"paused") }
    }
    @Published var engine = UserDefaults.standard.string(forKey:"engine") ?? "Google" {
        didSet { UserDefaults.standard.set(engine,forKey:"engine") }
    }
    @Published var entries=Entry.load(.standard) {
        didSet { if let value=try? JSONEncoder().encode(entries) {UserDefaults.standard.set(value,forKey:"actions.v1")} }
    }
    func available(_ s:String)->[Entry] {entries.filter{$0.matches(s,engine:engine)}}
}

final class SampleText: NSTextView {
    var onPick: ((String)->Void)?
    override func mouseDown(with event:NSEvent) {
        super.mouseDown(with:event)
        let r = selectedRange()
        if r.length > 0 { onPick?((string as NSString).substring(with:r)) }
    }
}
let example = "peptide"
struct Sample: NSViewRepresentable {
    let pick:(String)->Void
    func makeNSView(context:Context) -> SampleText {
        let v = SampleText(frame:NSRect(x:0,y:0,width:430,height:32))
        v.isEditable=false; v.isSelectable=true; v.drawsBackground=false
        v.string=example; v.font = .systemFont(ofSize:19,weight:.medium)
        v.textColor = .labelColor; v.alignment = .center; v.onPick=pick
        return v
    }
    func updateNSView(_ v:SampleText,context:Context) {}
}
struct Home: View {
    @ObservedObject var state:Model
    let pick:(String)->Void
    let perform:(Entry)->Void
    @ViewState private var tab=0
    var body: some View {
        VStack(spacing:18) {
            HStack(spacing:12) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:54,height:54)
                VStack(alignment:.leading,spacing:3) {
                    Text("PopSelection").font(.title.bold())
                    Label(!state.enabled ? "已暂停" : state.trusted ? "全局划词已开启":"仅可在此窗口试用",systemImage:"circle.fill")
                        .foregroundStyle(state.enabled && state.trusted ? Color.green:Color.secondary).font(.caption)
                }
                Spacer()
                Toggle("全局划词",isOn:$state.enabled).toggleStyle(.switch)
            }
            Picker("",selection:$tab) {
                Text("体验").tag(0); Text("工具栏").tag(1)
            }.pickerStyle(.segmented).labelsHidden().frame(width:210)
            if tab == 0 {
                VStack(spacing:16) {
                    if state.available(example).isEmpty {Text("当前工具不适用于示例单词").foregroundStyle(.secondary)}
                    else { Strip(items:state.available(example),run:perform)
                        .glassEffect(.regular.interactive(),in:RoundedRectangle(cornerRadius:23)) }
                    Sample(pick:pick).frame(height:30)
                    Text("拖选上方单词试用，悬停图标查看用途").foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity).frame(height:188)
                    .background(LinearGradient(colors:[.cyan.opacity(0.19),.blue.opacity(0.13),.indigo.opacity(0.21)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:24))
                HStack(spacing:14) {
                    Image(systemName:state.trusted ? "checkmark.shield.fill":"hand.raised.fill").font(.title).foregroundStyle(Color.accentColor)
                    VStack(alignment:.leading,spacing:4) {
                        Text(state.trusted ? "辅助功能已授权":"允许读取其他应用中的选文").bold()
                        Text(state.trusted ? "拖选或双击文字，按住 ⌥ 可跳过一次。":"在「辅助功能」中开启 PopSelection，再回到这里。").foregroundStyle(.secondary).font(.callout)
                    }
                    Spacer()
                    if !state.trusted {
                        Button("前往设置") {
                            let options = ["AXTrustedCheckOptionPrompt":true] as CFDictionary
                            _ = AXIsProcessTrustedWithOptions(options)
                            NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }.buttonStyle(.glassProminent)
                    }
                }.padding(15).background(.quaternary.opacity(0.5),in:RoundedRectangle(cornerRadius:18))
                Text("PopSelection 不保存选文。点击欧路会把选文交给词典。点击网站或搜索图标会向相应服务发送选文。翻译使用 Google 翻译。").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            } else {
                ActionsView(state:state)
            }
            Spacer(minLength:0)
            HStack {
                Label("关闭窗口后可从菜单栏再次打开",systemImage:"menubar.rectangle")
                Spacer()
                Button("退出 PopSelection") { NSApp.terminate(nil) }.buttonStyle(.link)
            }.font(.caption).foregroundStyle(.secondary)
        }.padding(24).frame(width:540,height:574)
    }
}

func readSelection(_ pid:pid_t) -> String? {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app,0.25)
    func attribute(_ node:AXUIElement,_ name:String) -> CFTypeRef? {
        var value:CFTypeRef?
        guard AXUIElementCopyAttributeValue(node,name as CFString,&value) == .success else { return nil }
        return value
    }
    guard let focus=attribute(app,kAXFocusedUIElementAttribute), CFGetTypeID(focus)==AXUIElementGetTypeID() else {return nil}
    var node = focus as! AXUIElement
    for _ in 0..<4 {
        AXUIElementSetMessagingTimeout(node,0.25)
        if attribute(node,kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole { return nil }
        if let value=attribute(node,kAXSelectedTextAttribute) as? String {return value}
        guard let parent=attribute(node,kAXParentAttribute), CFGetTypeID(parent)==AXUIElementGetTypeID() else {break}
        node=parent as! AXUIElement
    }
    return nil
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let state=Model()
    var status:NSStatusItem!
    var window:NSWindow!
    var panel:NSPanel!
    var monitors=[Any]()
    var start:NSPoint?
    var generation=0
    var timeout:Timer?
    var pauseItem:NSMenuItem!
    let worker=DispatchQueue(label:"io.github.goqivj.PopSelection.selection")
    func applicationDidFinishLaunching(_ note:Notification) {
        status=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image=NSImage(systemSymbolName:"selection.pin.in.out",accessibilityDescription:"PopSelection") ?? NSImage(systemSymbolName:"text.cursor",accessibilityDescription:"PopSelection")
        if status.button?.image == nil { status.button?.title="PS" }
        let menu=NSMenu()
        menu.delegate=self
        menu.addItem(withTitle:"PopSelection 设置与体验…",action:#selector(show),keyEquivalent:",").target=self
        pauseItem=menu.addItem(withTitle:"暂停划词",action:#selector(toggle),keyEquivalent:"")
        pauseItem.target=self
        menu.addItem(withTitle:"处理剪贴板文字",action:#selector(clipboard),keyEquivalent:"").target=self
        menu.addItem(.separator())
        menu.addItem(withTitle:"退出 PopSelection",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        status.menu=menu
        panel=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isFloatingPanel=true; panel.level = .popUpMenu; panel.isOpaque=false
        panel.backgroundColor = .clear; panel.hasShadow=true; panel.hidesOnDeactivate=false
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.transient,.ignoresCycle]
        panel.isReleasedWhenClosed=false
        let home=Home(state:state,pick:{ [weak self] s in self?.present(s,at:NSEvent.mouseLocation) },perform:{ [weak self] t in self?.run(t,example) })
        window=NSWindow(contentViewController:NSHostingController(rootView:home))
        window.title="PopSelection"; window.titleVisibility = .hidden; window.titlebarAppearsTransparent=true
        window.styleMask.remove(.resizable); window.isReleasedWhenClosed=false; window.center()
        if let m=NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.leftMouseUp,.scrollWheel], handler: { [weak self] e in self?.mouse(e) }) { monitors.append(m) }
        if let m=NSEvent.addLocalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.keyDown,.scrollWheel],handler:{ [weak self] e in
            if e.window !== self?.panel || e.type == .keyDown { self?.hide() }
            return e
        }) { monitors.append(m) }
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(switched),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        show()
    }
    func applicationDidBecomeActive(_ notification:Notification) { state.trusted=AXIsProcessTrusted() }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool { show(); return true }
    @objc func switched() { hide(); start=nil }
    @objc func show() { state.trusted=AXIsProcessTrusted(); window.makeKeyAndOrderFront(nil); NSApp.activate() }
    func menuWillOpen(_ menu:NSMenu) { pauseItem.title=state.enabled ? "暂停划词":"恢复划词" }
    @objc func toggle() { state.enabled.toggle(); hide() }
    @objc func clipboard() {
        guard let s=NSPasteboard.general.string(forType:.string), !s.isEmpty else { NSSound.beep(); return }
        present(s,at:NSEvent.mouseLocation)
    }
    func mouse(_ e:NSEvent) {
        let p=NSEvent.mouseLocation
        if e.type != .leftMouseUp {
            if panel.isVisible || start != nil { hide() }
            start = e.type == .leftMouseDown ? p:nil
            return
        }
        defer { start=nil }
        guard state.enabled, !e.modifierFlags.contains(.option),let a=start,
              hypot(a.x-p.x,a.y-p.y)>3 || e.clickCount>=2,
              let pid=NSWorkspace.shared.frontmostApplication?.processIdentifier else {return}
        state.trusted=AXIsProcessTrusted()
        guard state.trusted else {return}
        generation+=1
        let ticket=generation
        DispatchQueue.main.asyncAfter(deadline:.now()+0.09) { [weak self] in
            guard let self, ticket==self.generation else {return}
            self.worker.async {
                let s=readSelection(pid)
                DispatchQueue.main.async {
                    guard let s, self.state.enabled, self.generation==ticket, NSWorkspace.shared.frontmostApplication?.processIdentifier==pid else {return}
                    self.present(s,at:p)
                }
            }
        }
    }
    func hide() {
        generation+=1
        timeout?.invalidate(); timeout=nil
        panel.orderOut(nil); panel.contentView=nil
    }
    func present(_ text:String,at p:NSPoint) {
        hide()
        guard text.utf8.count<=500000, !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              let screen=NSScreen.screens.first(where:{$0.frame.contains(p)}) ?? NSScreen.main else {return}
        let items=state.available(text)
        guard !items.isEmpty else {return}
        let strip=Strip(items:items) { [weak self] t in self?.run(t,text) }
        let host=NSHostingView(rootView:strip)
        let size=host.fittingSize
        let glass=NSGlassEffectView(frame:.init(origin:.zero,size:size))
        glass.cornerRadius=21; glass.effectIsInteractive=true
        host.frame=glass.bounds; host.autoresizingMask=[.width,.height]; glass.contentView=host
        let area=screen.visibleFrame.insetBy(dx:6,dy:6)
        let x=max(area.minX,min(area.maxX-size.width,p.x-size.width/2))
        let y=p.y+size.height+22<=area.maxY ? p.y+22 : max(area.minY,p.y-size.height-22)
        panel.setFrame(.init(origin:.init(x:x,y:y),size:size),display:false)
        panel.contentView=glass; panel.orderFrontRegardless()
        timeout=Timer.scheduledTimer(withTimeInterval:8,repeats:false) { [weak self] _ in self?.hide() }
    }
    func dictionaryError() {
        let alert = NSAlert()
        alert.messageText = "无法打开欧路词典"
        alert.informativeText = "请确认已安装欧路词典 Lite 或增强版，打开词典后再试。"
        NSApp.activate()
        alert.runModal()
    }
    func run(_ item:Entry,_ text:String) {
        hide()
        guard let tool=item.tool else {
            if let url=item.webURL(text) { _ = NSWorkspace.shared.open(url) }
            return
        }
        if let s=tool.output(text) {
            NSPasteboard.general.clearContents()
            if !NSPasteboard.general.setString(s,forType:.string) { NSSound.beep() }
            let original=status.button?.image
            status.button?.image=NSImage(systemSymbolName:"checkmark.circle.fill",accessibilityDescription:"已复制")
            DispatchQueue.main.asyncAfter(deadline:.now()+0.85) { [weak self] in self?.status.button?.image=original }
        } else if let url=tool.url(text,engine:state.engine) {
            if tool == .eudic {
                let workspace = NSWorkspace.shared
                guard let target = workspace.urlForApplication(toOpen:url),
                      let id = Bundle(url:target)?.bundleIdentifier,
                      ["com.eusoft.freeeudic", "com.eusoft.eudic"].contains(id.lowercased()) else {
                    dictionaryError()
                    return
                }
                workspace.open([url], withApplicationAt:target, configuration:NSWorkspace.OpenConfiguration()) { [weak self] _, error in
                    if error != nil { DispatchQueue.main.async { self?.dictionaryError() } }
                }
                return
            }
            if !NSWorkspace.shared.open(url) { NSSound.beep() }
        }
    }
}
let args=CommandLine.arguments
if args.contains("--icon") { try drawIcons(args.last!); exit(0) }
if args.contains("--test") {
    precondition(Tool.clean.output("a\r\nb\n\nc")=="a b\n\nc")
    precondition(Tool.upper.output("aBc")=="ABC" && Tool.lower.output("aBc")=="abc")
    precondition(Tool.copy.output(" 空 ")==" 空 ")
    precondition(Tool.link.url("file:///etc",engine:"")==nil && Tool.link.url("https://example.org",engine:"") != nil)
    precondition(Tool.search.url("a+b &",engine:"Bing")!.absoluteString.hasSuffix("a%2Bb%20%26"))
    precondition(Tool.translate.url("你好",engine:"")!.absoluteString.contains("tl=en"))
    precondition(Tool.scholar.url("protein",engine:"")!.host=="scholar.google.com")
    precondition(Tool.eudic.url(" peptide ",engine:"")?.absoluteString == "eudic://dict/peptide")
    precondition(Tool.eudic.url("β/A + B?#",engine:"")?.absoluteString == "eudic://dict/%CE%B2%2FA%20%2B%20B%3F%23")
    precondition(Tool.eudic.url("多肽",engine:"")?.lastPathComponent == "多肽")
    precondition(Tool.eudic.url(String(repeating:"a",count:257),engine:"") == nil)
    let test=Entry(name:"test",template:"https://example.org/?q={text}")
    precondition(test.webURL("A&B +")?.absoluteString=="https://example.org/?q=A%26B%20%2B")
    precondition(Entry(template:"https://{text}.example.org/").webURL("abc")==nil)
    precondition(Entry(template:"file:///test/{text}").webURL("abc")==nil)
    precondition(Tool.squash.output(" a b ")=="ab" && Tool.title.output("a b")=="A B")
    let saved=try JSONEncoder().encode([test])
    let decoded=try JSONDecoder().decode([Entry].self,from:saved)
    precondition(decoded==[test])
    for t in Tool.allCases {precondition(NSImage(systemSymbolName:t.info.1,accessibilityDescription:nil) != nil,t.info.1)}
    print("actions OK; AX trusted:",AXIsProcessTrusted())
    exit(0)
}
let app=NSApplication.shared
let delegate=App()
app.delegate=delegate
app.setActivationPolicy(.accessory)
app.run()
