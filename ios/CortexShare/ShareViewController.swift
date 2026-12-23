import UIKit
import UniformTypeIdentifiers
import ImageIO

final class ShareViewController: UIViewController {
    private let tr = Locale.preferredLanguages.first?.hasPrefix("tr") == true
    private let question = UITextView()
    private let save = UIButton(type: .system)
    private let status = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let title = UILabel()
        title.text = tr ? "Cortex’e sor" : "Ask Cortex"
        title.font = .preferredFont(forTextStyle: .title2)
        status.numberOfLines = 0
        status.textColor = .secondaryLabel
        status.text = tr ? "Sorunu ekleyebilirsin. Taslağı göndermek için Cortex’i aç."
                         : "Add an optional question. Open Cortex to review and send your draft."
        question.font = .preferredFont(forTextStyle: .body)
        question.backgroundColor = .secondarySystemBackground
        question.layer.cornerRadius = 12
        question.accessibilityLabel = tr ? "Soru" : "Question"
        question.heightAnchor.constraint(equalToConstant: 92).isActive = true
        save.configuration = .filled()
        save.setTitle(tr ? "Cortex’e kaydet" : "Save to Cortex", for: .normal)
        save.addTarget(self, action: #selector(commit), for: .touchUpInside)
        let cancel = UIButton(type: .system)
        cancel.setTitle(tr ? "Vazgeç" : "Cancel", for: .normal)
        cancel.addTarget(self, action: #selector(dismissShare), for: .touchUpInside)
        let row = UIStackView(arrangedSubviews: [cancel, save])
        row.distribution = .fillEqually
        let stack = UIStackView(arrangedSubviews: [title, status, question, row])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: guide.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -20)
        ])
        preferredContentSize = CGSize(width: 380, height: 340)
    }

    @objc private func dismissShare() {
        extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
    }

    @objc private func commit() {
        save.isEnabled = false
        question.resignFirstResponder()
        let prompt = question.text ?? ""
        let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
        let providers = items.flatMap { $0.attachments ?? [] }
        let image = UTType.image.identifier
        let url = UTType.url.identifier
        let text = UTType.plainText.identifier
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(image) }) {
            provider.loadFileRepresentation(forTypeIdentifier: image) { file, _ in
                guard let file = file, let jpeg = try? SharedDraft.jpeg(
                    CGImageSourceCreateWithURL(file as CFURL, nil)) else { return self.finish(nil) }
                self.finish(SharedDraft(text: prompt, image: jpeg))
            }
            return
        }
        for type in [url, text] {
            guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(type) })
                else { continue }
            provider.loadItem(forTypeIdentifier: type) { value, _ in
                let content = (value as? URL)?.absoluteString ?? (value as? String)
                self.saveText(content, prompt: prompt)
            }
            return
        }
        saveText(items.first?.attributedContentText?.string, prompt: prompt)
    }

    private func saveText(_ text: String?, prompt: String) {
        guard let content = text, !content.isEmpty else { return finish(nil) }
        finish(SharedDraft(text: [prompt, content].filter { !$0.isEmpty }.joined(separator: "\n\n"), image: nil))
    }

    private func finish(_ draft: SharedDraft?) {
        DispatchQueue.main.async {
            guard let draft = draft, (try? draft.save()) != nil else {
                self.save.isEnabled = true
                self.status.text = self.tr ? "Kaydedilemedi. Cortex’i açıp tekrar dene."
                                            : "Could not save. Open Cortex and try again."
                return
            }
            self.extensionContext?.completeRequest(returningItems: nil)
        }
    }
}
