import UIKit
import UniformTypeIdentifiers
import ImageIO

final class ShareController: UIViewController, UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate {
    private let files = FileManager.default
    private var folder: URL?
    private var draft = [String]()
    private var paths = [String]()
    private var chats = [[String:String]]()
    private var filtered = [[String:String]]()
    private var selected = Set<String>()
    private var account = ""
    private let table = UITableView()
    private let note = UITextField()
    private let search = UISearchBar()
    private let preview = UILabel()
    private let image = UIImageView()
    private let continueButton = UIButton(type: .system)
    private var committed = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let glass = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        glass.frame = view.bounds
        glass.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        view.addSubview(glass)
        let cancel = UIButton(type: .system)
        cancel.setTitle("Abbrechen", for: .normal)
        cancel.addTarget(self,action:#selector(closeShare),for:.touchUpInside)
        let title = UILabel()
        title.text = "mancAgram"
        title.textAlignment = .center
        title.font = .boldSystemFont(ofSize: 18)
        let top = UIStackView(arrangedSubviews:[cancel,title,continueButton])
        continueButton.setTitle("Weiter",for:.normal)
        continueButton.addTarget(self,action:#selector(prepareShare),for:.touchUpInside)
        continueButton.isEnabled = false
        preview.text = "Inhalte werden geladen …"
        preview.numberOfLines = 4
        preview.font = .preferredFont(forTextStyle:.footnote)
        image.contentMode = .scaleAspectFit
        image.isHidden = true
        image.widthAnchor.constraint(equalToConstant:62).isActive = true
        let media = UIStackView(arrangedSubviews:[image,preview])
        media.spacing = 10
        note.placeholder = "Nachricht hinzufügen"
        note.borderStyle = .roundedRect
        search.placeholder = "Chats und Gruppen suchen"
        search.delegate = self
        search.searchBarStyle = .minimal
        table.dataSource = self
        table.delegate = self
        table.backgroundColor = .clear
        table.keyboardDismissMode = .onDrag
        let hint = UILabel()
        hint.numberOfLines = 0
        hint.text = "Nach „Weiter“ mancAgram öffnen und dort mit „Senden“ bestätigen."
        hint.font = .preferredFont(forTextStyle:.footnote)
        let stack = UIStackView(arrangedSubviews:[top,media,note,search,table,hint])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:safe.leadingAnchor,constant:16),
            stack.trailingAnchor.constraint(equalTo:safe.trailingAnchor,constant:-16),
            stack.topAnchor.constraint(equalTo:safe.topAnchor,constant:12),
            stack.bottomAnchor.constraint(equalTo:view.keyboardLayoutGuide.topAnchor,constant:-8)])
        guard let root = files.containerURL(forSecurityApplicationGroupIdentifier:"group.com.mancagram.app") else {
            preview.text = "Gemeinsame App-Gruppe fehlt. Bitte die Signierung der App und der Teilen-Erweiterung prüfen."
            return
        }
        let directory = root.appendingPathComponent("recipients.json")
        if let data = try? Data(contentsOf:directory),
           let obj = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
           let id = obj["account"] as? String,
           let rows = obj["chats"] as? [[String:String]],
           let date = obj["timestamp"] as? Double, Date().timeIntervalSince1970-date < 86400 {
            account = id
            chats = rows
            filtered = rows
            if let rgb = obj["accent"] as? Int {
                view.tintColor = UIColor(red:CGFloat(rgb>>16&255)/255,green:CGFloat(rgb>>8&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
            }
        }
        if chats.isEmpty {
            search.isHidden = true
            hint.text = "Empfänger in mancAgram auswählen. Nach „Weiter“ die App öffnen."
        }
        let dir = root.appendingPathComponent(UUID().uuidString)
        do {
            try files.createDirectory(at:dir,withIntermediateDirectories:false,attributes:[.protectionKey:FileProtectionType.complete])
            folder = dir
        } catch { preview.text = "Speicher nicht verfügbar."; return }
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        guard !providers.isEmpty, providers.count <= 50 else {preview.text = "Bitte 1 bis 50 Inhalte auswählen.";return}
        load(providers,0,dir)
    }

    private func load(_ providers:[NSItemProvider],_ i:Int,_ dir:URL) {
        if i == providers.count {
            let names = paths.map { URL(fileURLWithPath:$0).lastPathComponent }
            preview.text = (draft + names).joined(separator:"\n")
            if let path = paths.first, let src = CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil),
               let thumb = CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:168,kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary) {
                image.isHidden = false
                image.image = UIImage(cgImage:thumb)
            }
            continueButton.isEnabled = !paths.isEmpty || !draft.isEmpty
            return
        }
        let p = providers[i]
        let types = p.registeredTypeIdentifiers.compactMap { UTType($0) }
        let fileType = types.first { $0.conforms(to:.image) || $0.conforms(to:.movie) || $0.conforms(to:.audio) || $0.conforms(to:.pdf) }
        let textType = types.first { $0 == .url || $0.conforms(to:.plainText) }
        let received: (String?,Bool)->Void = { [weak self] value, isFile in
            DispatchQueue.main.async {
                guard let self = self else {return}
                guard let value = value, !value.isEmpty else {self.preview.text = "Inhalt ist nicht verfügbar. Bitte erneut teilen.";return}
                if isFile {self.paths.append(value)} else {self.draft.append(value)}
                self.load(providers,i+1,dir)
            }
        }
        if fileType == nil, !types.contains(.fileURL), let textType = textType {
            p.loadItem(forTypeIdentifier:textType.identifier,options:nil) { item,_ in
                if let url = item as? URL {received(url.isFileURL ? nil : url.absoluteString,false)}
                else if let data = item as? Data {received(String(data:data,encoding:.utf8),false)}
                else {received(item as? String,false)}
            }
            return
        }
        let copy: (URL?)->Void = { source in
            guard let source = source,source.isFileURL else {received(nil,true);return}
            do {
                let sub = dir.appendingPathComponent(String(i))
                let fm = FileManager.default
                try fm.createDirectory(at:sub,withIntermediateDirectories:false)
                let meta = try source.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey])
                guard meta.isRegularFile == true, meta.isSymbolicLink != true else {received(nil,true);return}
                var out = sub.appendingPathComponent(source.lastPathComponent)
                if out.pathExtension.isEmpty,let ext = fileType?.preferredFilenameExtension {out.appendPathExtension(ext)}
                try fm.copyItem(at:source,to:out)
                try fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:out.path)
                received(out.path,true)
            } catch {received(nil,true)}
        }
        if let file = fileType ?? types.first(where: { $0.conforms(to:.data) && !$0.conforms(to:.url) }) {
            p.loadFileRepresentation(forTypeIdentifier:file.identifier) { url,_ in copy(url) }
        } else {
            p.loadItem(forTypeIdentifier:UTType.fileURL.identifier,options:nil) { item,_ in
                guard let url = item as? URL else {received(nil,true);return}
                let access = url.startAccessingSecurityScopedResource()
                defer {if access {url.stopAccessingSecurityScopedResource()}}
                copy(url)
            }
        }
    }

    func searchBar(_ searchBar:UISearchBar,textDidChange text:String) {
        filtered = chats.filter {text.isEmpty || ($0["title"] ?? "").localizedCaseInsensitiveContains(text)}
        table.reloadData()
    }
    func tableView(_ tableView:UITableView,numberOfRowsInSection section:Int)->Int { filtered.count }
    func tableView(_ tableView:UITableView,cellForRowAt indexPath:IndexPath)->UITableViewCell {
        let row = filtered[indexPath.row]
        let cell = UITableViewCell(style:.default,reuseIdentifier:nil)
        cell.backgroundColor = .clear
        cell.textLabel?.text = row["title"]
        cell.accessoryType = selected.contains(row["id"] ?? "") ? .checkmark : .none
        return cell
    }
    func tableView(_ tableView:UITableView,didSelectRowAt indexPath:IndexPath) {
        guard let id = filtered[indexPath.row]["id"] else {return}
        if !selected.insert(id).inserted {selected.remove(id)}
        table.reloadData()
    }
    @objc private func prepareShare() {
        guard let dir = folder else {return}
        do {
            let payload:[String:Any] = ["account":account,"selected":Array(selected),"files":paths,"text":draft.joined(separator:"\n"),"note":note.text ?? ""]
            let data = try JSONSerialization.data(withJSONObject:payload)
            try data.write(to:dir.appendingPathComponent("pending.json"),options:[.atomic,.completeFileProtection])
            committed = true
            extensionContext?.completeRequest(returningItems:nil)
        } catch {preview.text = "Übergabe fehlgeschlagen. Bitte erneut versuchen."}
    }
    @objc private func closeShare() {
        extensionContext?.cancelRequest(withError:NSError(domain:NSCocoaErrorDomain,code:NSUserCancelledError))
    }
    deinit {if !committed,let dir = folder {try? files.removeItem(at:dir)}}
}
