import UIKit
import UniformTypeIdentifiers
import ImageIO

private final class RecipientCell: UICollectionViewCell {
    private let avatar = UIImageView()
    private let label = UILabel()
    private let initial = UILabel()
    private let mark = UIImageView(image:UIImage(systemName:"checkmark.circle.fill"))
    override init(frame: CGRect) {
        super.init(frame:frame)
        avatar.contentMode = .scaleAspectFill
        avatar.clipsToBounds = true
        avatar.layer.cornerRadius = 27
        avatar.layer.borderWidth = 1
        initial.font = .boldSystemFont(ofSize:21)
        initial.textAlignment = .center
        label.font = .systemFont(ofSize:13,weight:.semibold)
        label.numberOfLines = 2
        label.textAlignment = .center
        mark.layer.cornerRadius = 11
        mark.backgroundColor = .systemBackground
        for item in [avatar,initial,label,mark] {
            item.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(item)
        }
        NSLayoutConstraint.activate([
            avatar.heightAnchor.constraint(equalToConstant:54),
            avatar.widthAnchor.constraint(equalToConstant:54),
            avatar.topAnchor.constraint(equalTo:contentView.topAnchor,constant:3),
            avatar.centerXAnchor.constraint(equalTo:contentView.centerXAnchor),
            initial.centerXAnchor.constraint(equalTo:avatar.centerXAnchor),
            initial.centerYAnchor.constraint(equalTo:avatar.centerYAnchor),
            mark.centerXAnchor.constraint(equalTo:avatar.trailingAnchor,constant:-5),
            mark.centerYAnchor.constraint(equalTo:avatar.bottomAnchor,constant:-6),
            mark.widthAnchor.constraint(equalToConstant:22),
            mark.heightAnchor.constraint(equalToConstant:22),
            label.topAnchor.constraint(equalTo:avatar.bottomAnchor,constant:5),
            label.leadingAnchor.constraint(equalTo:contentView.leadingAnchor),
            label.trailingAnchor.constraint(equalTo:contentView.trailingAnchor)
        ])
        isAccessibilityElement = true
    }
    required init?(coder:NSCoder) { return nil }
    func configure(_ row:[String:String], active:Bool, color:UIColor) {
        label.text = row["title"]
        accessibilityLabel = label.text
        accessibilityTraits = active ? [.button,.selected] : [.button]
        avatar.backgroundColor = color.withAlphaComponent(0.18)
        avatar.layer.borderColor = color.withAlphaComponent(0.75).cgColor
        avatar.image = row["thumb"].flatMap { Data(base64Encoded:$0) }.flatMap { UIImage(data:$0) }
        initial.text = avatar.image == nil ? String((label.text ?? "").prefix(1)).uppercased() : nil
        mark.tintColor = color
        mark.isHidden = !active
    }
}

final class ShareController: UIViewController, UISearchBarDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private let files = FileManager.default
    private var folder: URL?
    private var draft = [String]()
    private var paths = [String]()
    private var chats = [[String:String]]()
    private var filtered = [[String:String]]()
    private var selected = Set<String>()
    private var account = ""
    private let table = UICollectionView(frame:.zero,collectionViewLayout:UICollectionViewFlowLayout())
    private var loaded = false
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
        table.register(RecipientCell.self,forCellWithReuseIdentifier:"recipient")
        table.dataSource = self
        table.delegate = self
        table.backgroundColor = .clear
        table.keyboardDismissMode = .onDrag
        table.alwaysBounceVertical = true
        let hint = UILabel()
        hint.numberOfLines = 0
        hint.text = "Nach „Senden“ mancAgram öffnen. Der Versand startet dort mit deinem aktiven Konto."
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
        guard let root = ShareContainer.root else {
            hint.text = nil
            search.isHidden = true
            note.isHidden = true
            preview.text = "iOS gewährt keinen Zugriff auf die gemeinsame App-Gruppe. Haupt-App und Teilen-Erweiterung benötigen dieselbe freigegebene Gruppe in beiden Signaturen."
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
        if !chats.isEmpty {continueButton.setTitle("Senden",for:.normal)}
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
            loaded = !paths.isEmpty || !draft.isEmpty
            updateAction()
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
    private func updateAction() {
        continueButton.isEnabled = loaded && (chats.isEmpty || !selected.isEmpty) && !committed
    }
    func collectionView(_ collectionView:UICollectionView,numberOfItemsInSection section:Int)->Int { filtered.count }
    func collectionView(_ collectionView:UICollectionView,layout collectionViewLayout:UICollectionViewLayout,sizeForItemAt indexPath:IndexPath)->CGSize {
        let w = collectionView.bounds.width
        let columns = max(1,floor((w+10)/92))
        return CGSize(width:max(1,floor((w+10)/columns)-10),height:98)
    }
    func collectionView(_ collectionView:UICollectionView,cellForItemAt indexPath:IndexPath)->UICollectionViewCell {
        let row = filtered[indexPath.item]
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier:"recipient",for:indexPath)
        (cell as? RecipientCell)?.configure(row,active:selected.contains(row["id"] ?? ""),color:view.tintColor)
        return cell
    }
    func collectionView(_ collectionView:UICollectionView,didSelectItemAt indexPath:IndexPath) {
        guard let id = filtered[indexPath.item]["id"] else {return}
        if !selected.insert(id).inserted {selected.remove(id)}
        collectionView.deselectItem(at:indexPath,animated:false)
        collectionView.reloadItems(at:[indexPath])
        updateAction()
    }
    override func viewWillTransition(to size:CGSize,with coordinator:UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to:size,with:coordinator)
        coordinator.animate(alongsideTransition:nil) { _ in self.table.collectionViewLayout.invalidateLayout() }
    }
    @objc private func prepareShare() {
        guard let dir = folder, continueButton.isEnabled, !committed else {return}
        do {
            let payload:[String:Any] = ["account":account,"confirmed":!selected.isEmpty,"selected":Array(selected),"files":paths,"text":draft.joined(separator:"\n"),"note":note.text ?? ""]
            let data = try JSONSerialization.data(withJSONObject:payload)
            try data.write(to:dir.appendingPathComponent("pending.json"),options:[.atomic,.completeFileProtection])
            committed = true
            updateAction()
            extensionContext?.completeRequest(returningItems:nil)
        } catch {preview.text = "Übergabe fehlgeschlagen. Bitte erneut versuchen."}
    }
    @objc private func closeShare() {
        extensionContext?.cancelRequest(withError:NSError(domain:NSCocoaErrorDomain,code:NSUserCancelledError))
    }
    deinit {if !committed,let dir = folder {try? files.removeItem(at:dir)}}
}
