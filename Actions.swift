// PopSelection 1.3 · Codex · action preferences and icon strip
import SwiftUI
struct Entry: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var enabled = true
    var name = ""
    var icon = "globe"
    var template = ""
    var tool:Tool? { Tool(rawValue:id) }
    var info:(String,String,String) { tool?.info ?? (name,icon,webURL("sample")?.host ?? "") }
    func webURL(_ text:String) -> URL? {
        let term=text.trimmingCharacters(in:.whitespacesAndNewlines)
        let marker="{text}"
        guard !term.isEmpty, term.utf8.count <= 6000, template.hasPrefix("https://"),
              template.components(separatedBy:marker).count==2,
              let slash=template.dropFirst(8).firstIndex(where: { "/?".contains($0) }),
              template[slash...].contains(marker),
              let encoded=term.addingPercentEncoding(withAllowedCharacters:.alphanumerics),
              let url=URL(string:template.replacingOccurrences(of:marker,with:encoded)),
              url.host?.isEmpty==false,url.user==nil,url.password==nil else {return nil}
        return url
    }
    func matches(_ s:String,engine:String) -> Bool {
        guard enabled else {return false}
        guard let t=tool else {return webURL(s) != nil}
        switch t {
        case .copy,.upper,.lower,.clean,.squash,.title: return true
        default: return t.url(s,engine:engine) != nil
        }
    }
    static func load(_ prefs:UserDefaults) -> [Entry] {
        let data=prefs.data(forKey:"actions.v1") ?? Data()
        var items=(try? JSONDecoder().decode([Entry].self,from:data)) ?? []
        for t in Tool.allCases where !items.contains(where:{$0.tool==t}) {
            items.append(Entry(id:t.rawValue,enabled:prefs.object(forKey:t.rawValue) as? Bool ?? t.initial))
        }
        return items
    }
}

struct Glyph:View {
    let symbol:String
    let title:String
    let hint:String
    let action:()->Void
    @ViewState private var hover=false
    var body:some View {
        Button(action:action) {
            Image(systemName:symbol).font(.system(size:15,weight:.medium))
                .frame(width:34,height:34)
                .background(hover ? Color.primary.opacity(0.12):Color.clear,in:Circle())
                .contentShape(Circle())
        }.buttonStyle(.plain).help(hint).accessibilityLabel(title).onHover {hover=$0}
    }
}
struct Strip:View {
    let items:[Entry]
    let run:(Entry)->Void
    @ViewState private var page=0
    var body:some View {
        let pages=max(1,(items.count+6)/7)
        let current=page % pages
        HStack(spacing:2) {
            ForEach(Array(items.dropFirst(current*7).prefix(7))) { item in
                Glyph(symbol:item.info.1,title:item.info.0,hint:item.info.0+" · "+item.info.2) {run(item)}
            }
            if pages>1 {
                Divider().frame(height:16)
                Glyph(symbol:current==pages-1 ? "arrow.uturn.backward":"ellipsis",title:"切换工具",hint:"第 \(current+1) / \(pages) 页，点击切换") {page=(current+1)%pages}
            }
        }.padding(4).fixedSize()
    }
}

struct Editor:View {
    @Binding var draft:Entry
    let save:()->Void
    let cancel:()->Void
    let remove:(()->Void)?
    @ViewState private var confirm=false
    let icons=["globe","books.vertical","character.book.closed","atom","flask","map","play.rectangle","cart","newspaper","star","lightbulb","link"]
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Text(remove == nil ? "添加网站":"编辑网站").font(.title2.bold())
            TextField("名称，例如 PubMed",text:$draft.name)
            HStack(spacing:2) {
                ForEach(icons,id:\.self) { icon in
                    Button {draft.icon=icon} label:{
                        Image(systemName:icon).frame(width:31,height:31)
                            .background(draft.icon==icon ? Color.accentColor.opacity(0.24):Color.clear,in:Circle())
                    }.buttonStyle(.plain)
                }
            }
            TextField("https://pubmed.ncbi.nlm.nih.gov/?term={text}",text:$draft.template)
            Text("把搜索网址里的关键词换成 {text}。只支持 HTTPS，点击图标后选文会发送给该网站。").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack {
                Button("填入 PubMed 示例") {draft.name="PubMed";draft.icon="flask";draft.template="https://pubmed.ncbi.nlm.nih.gov/?term={text}"}.buttonStyle(.link)
                Spacer()
                Text(draft.webURL("peptide")?.host ?? "请填写有效模板").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            HStack {
                if let remove {
                    Button("移除",role:.destructive) {confirm=true}
                        .confirmationDialog("移除此网站？",isPresented:$confirm) {Button("移除",role:.destructive,action:remove)}
                }
                Spacer()
                Button("取消",action:cancel).keyboardShortcut(.cancelAction)
                Button("保存",action:save).keyboardShortcut(.defaultAction)
                    .disabled(draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || draft.webURL("peptide")==nil)
            }
        }.textFieldStyle(.roundedBorder).padding(24).frame(width:472)
    }
}

struct ActionsView:View {
    @ObservedObject var state:Model
    @ViewState private var editing=false
    @ViewState private var draft=Entry()
    func move(_ id:String,_ delta:Int) {
        guard let i=state.entries.firstIndex(where:{$0.id==id}),state.entries.indices.contains(i+delta) else {return}
        state.entries.swapAt(i,i+delta)
    }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Picker("搜索",selection:$state.engine) {
                    ForEach(["Google","Bing","百度"],id:\.self) { Text($0) }
                }.frame(width:158)
                Spacer()
                Button {draft=Entry();editing=true} label:{Label("添加网站",systemImage:"plus")}.buttonStyle(.glass)
            }
            Text("勾选要显示的工具，用箭头排序。每页最多 7 个，点 … 翻页。").font(.callout).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
            ScrollView {
                VStack(spacing:0) {
                    ForEach(state.entries) { item in
                        HStack(spacing:12) {
                            Toggle(item.info.0,isOn:Binding(get:{item.enabled},set:{ value in
                                if let i=state.entries.firstIndex(where:{$0.id==item.id}) {state.entries[i].enabled=value}
                            })).labelsHidden().toggleStyle(.checkbox)
                            .disabled(item.enabled && state.entries.filter(\.enabled).count==1)
                            Image(systemName:item.info.1).frame(width:20)
                            Text(item.info.0).lineLimit(1)
                            Spacer()
                            if item.tool==nil {
                                Button("编辑") {draft=item;editing=true}.buttonStyle(.link)
                            }
                            Button {move(item.id,-1)} label:{Image(systemName:"chevron.up").frame(width:20,height:24)}.disabled(item.id==state.entries.first?.id).help("上移")
                            Button {move(item.id,1)} label:{Image(systemName:"chevron.down").frame(width:20,height:24)}.disabled(item.id==state.entries.last?.id).help("下移")
                        }.buttonStyle(.borderless).padding(.horizontal,14).frame(height:38).help(item.info.2)
                        if item.id != state.entries.last?.id {Divider().padding(.leading,44)}
                    }
                }.background(.quaternary.opacity(0.4),in:RoundedRectangle(cornerRadius:16))
            }
        }.sheet(isPresented:$editing) {
            Editor(draft:$draft,save:{
                if let i=state.entries.firstIndex(where:{$0.id==draft.id}) {state.entries[i]=draft}
                else {state.entries.insert(draft,at:0)}
                editing=false
            },cancel:{editing=false},remove:state.entries.contains(where:{$0.id==draft.id}) ? {
                state.entries.removeAll{$0.id==draft.id}
                if !state.entries.contains(where:{$0.enabled}) {state.entries[0].enabled=true}
                editing=false
            }:nil)
        }
    }
}
