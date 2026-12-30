import Foundation
import UIKit
import UniformTypeIdentifiers

/// Share Extension view controller for clipping recipe web links from Safari and other apps
/// into Hearth's shared App Group queue (`ShareQueueBridge`).
final class ShareViewController: UIViewController {
    private enum ShareState {
        case loading
        case saved(URL)
        case unsupported
    }

    private var hasCompleted = false
    private var didAttemptOpen = false
    private var autoOpenWorkItem: DispatchWorkItem?
    private var savedURL: URL?

    // MARK: - Warm Editorial Palette (matches Hearth theme)

    private static let paperBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x20 / 255.0, green: 0x1C / 255.0, blue: 0x19 / 255.0, alpha: 1.0)
            : UIColor(red: 0xFA / 255.0, green: 0xF6 / 255.0, blue: 0xF0 / 255.0, alpha: 1.0)
    }

    private static let cardBorder = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x3A / 255.0, green: 0x33 / 255.0, blue: 0x2E / 255.0, alpha: 1.0)
            : UIColor(red: 0xE6 / 255.0, green: 0xDC / 255.0, blue: 0xCF / 255.0, alpha: 1.0)
    }

    private static let terracottaAccent = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xDA / 255.0, green: 0x73 / 255.0, blue: 0x54 / 255.0, alpha: 1.0)
            : UIColor(red: 0xC4 / 255.0, green: 0x5B / 255.0, blue: 0x3C / 255.0, alpha: 1.0)
    }

    private static let primaryInk = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xF5 / 255.0, green: 0xEE / 255.0, blue: 0xE6 / 255.0, alpha: 1.0)
            : UIColor(red: 0x26 / 255.0, green: 0x1F / 255.0, blue: 0x1B / 255.0, alpha: 1.0)
    }

    private static let secondaryInk = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xB5 / 255.0, green: 0xA8 / 255.0, blue: 0x9E / 255.0, alpha: 1.0)
            : UIColor(red: 0x6B / 255.0, green: 0x5E / 255.0, blue: 0x55 / 255.0, alpha: 1.0)
    }

    // MARK: - Views

    private let dimView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        view.alpha = 0
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let cardView: UIView = {
        let view = UIView()
        view.backgroundColor = ShareViewController.paperBackground
        view.layer.cornerRadius = 24
        view.layer.cornerCurve = .continuous
        view.layer.borderWidth = 1
        view.layer.borderColor = ShareViewController.cardBorder.cgColor
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.16
        view.layer.shadowRadius = 24
        view.layer.shadowOffset = CGSize(width: 0, height: 10)
        view.alpha = 0
        view.transform = CGAffineTransform(translationX: 0, y: 20).scaledBy(x: 0.96, y: 0.96)
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let badgeView: UIView = {
        let view = UIView()
        view.backgroundColor = ShareViewController.terracottaAccent.withAlphaComponent(0.14)
        view.layer.cornerRadius = 26
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let iconImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.tintColor = ShareViewController.terracottaAccent
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()

    private let spinner: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .medium)
        indicator.color = ShareViewController.terracottaAccent
        indicator.hidesWhenStopped = true
        indicator.translatesAutoresizingMaskIntoConstraints = false
        return indicator
    }()

    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = ShareViewController.serifTitleFont()
        label.textColor = ShareViewController.primaryInk
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let subtitleLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.textColor = ShareViewController.secondaryInk
        label.textAlignment = .center
        label.numberOfLines = 3
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let domainPillLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = ShareViewController.terracottaAccent
        label.textAlignment = .center
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingMiddle
        label.isHidden = true
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let doneButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.title = "Done"
        config.baseBackgroundColor = ShareViewController.terracottaAccent
        config.baseForegroundColor = .white
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 28, bottom: 12, trailing: 28)
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        setupLayout()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: ShareViewController, _) in
            self.cardView.layer.borderColor = Self.cardBorder.cgColor
        }
        applyState(.loading)
        animateCardIn()
        processSharedItems()
    }

    // MARK: - Layout

    private func setupLayout() {
        view.addSubview(dimView)
        view.addSubview(cardView)

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleDoneTapped))
        dimView.addGestureRecognizer(tapGesture)

        badgeView.addSubview(iconImageView)
        badgeView.addSubview(spinner)

        let stack = UIStackView(arrangedSubviews: [
            badgeView,
            titleLabel,
            domainPillLabel,
            subtitleLabel,
            doneButton
        ])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        stack.setCustomSpacing(16, after: badgeView)
        stack.setCustomSpacing(20, after: subtitleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false

        cardView.addSubview(stack)
        doneButton.addTarget(self, action: #selector(handleDoneTapped), for: .touchUpInside)

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            cardView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            cardView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            cardView.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            cardView.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
            cardView.widthAnchor.constraint(lessThanOrEqualToConstant: 340),
            cardView.widthAnchor.constraint(greaterThanOrEqualToConstant: 280),

            badgeView.widthAnchor.constraint(equalToConstant: 52),
            badgeView.heightAnchor.constraint(equalToConstant: 52),

            iconImageView.centerXAnchor.constraint(equalTo: badgeView.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: badgeView.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 24),
            iconImageView.heightAnchor.constraint(equalToConstant: 24),

            spinner.centerXAnchor.constraint(equalTo: badgeView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: badgeView.centerYAnchor),

            stack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 28),
            stack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -24),

            doneButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 140)
        ])
    }

    private func animateCardIn() {
        UIView.animate(
            withDuration: 0.28,
            delay: 0,
            usingSpringWithDamping: 0.86,
            initialSpringVelocity: 0.4,
            options: [.curveEaseOut]
        ) {
            self.dimView.alpha = 1
            self.cardView.alpha = 1
            self.cardView.transform = .identity
        }
    }

    private func applyState(_ state: ShareState) {
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold)
        switch state {
        case .loading:
            spinner.startAnimating()
            iconImageView.isHidden = true
            titleLabel.text = "Saving to \(AppConfig.appName)…"
            domainPillLabel.isHidden = true
            subtitleLabel.text = "Preparing your recipe link for import."
            doneButton.isEnabled = true

        case .saved(let url):
            spinner.stopAnimating()
            iconImageView.isHidden = false
            iconImageView.image = UIImage(systemName: "checkmark", withConfiguration: symbolConfig)
            titleLabel.text = "Saved to \(AppConfig.appName)"
            if let host = url.host?.replacingOccurrences(of: "^www\\.", with: "", options: .regularExpression),
               !host.isEmpty {
                domainPillLabel.text = host
                domainPillLabel.isHidden = false
            } else {
                domainPillLabel.isHidden = true
            }
            subtitleLabel.text = "Open \(AppConfig.appName) anytime to finish importing this recipe."
            doneButton.isEnabled = true

        case .unsupported:
            spinner.stopAnimating()
            iconImageView.isHidden = false
            iconImageView.image = UIImage(systemName: "link.badge.plus", withConfiguration: symbolConfig)
            titleLabel.text = "No Recipe Link Found"
            domainPillLabel.isHidden = true
            subtitleLabel.text = "Share a web link from Safari or another app to save it to \(AppConfig.appName)."
            doneButton.isEnabled = true
        }
    }

    // MARK: - Share Extraction

    private func processSharedItems() {
        let inputItems = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let providers = inputItems.flatMap { $0.attachments ?? [] }

        Task { @MainActor [weak self] in
            guard let self else { return }
            if let url = await self.extractFirstWebURL(from: providers) {
                self.savedURL = url
                ShareQueueBridge.enqueue(urlString: url.absoluteString)
                self.applyState(.saved(url))
                self.scheduleAutoOpen()
            } else {
                self.applyState(.unsupported)
            }
        }
    }

    private func extractFirstWebURL(from providers: [NSItemProvider]) async -> URL? {
        let urlTypeID = UTType.url.identifier
        let textTypeID = UTType.plainText.identifier

        // Pass 1: Prefer explicit URL attachments.
        for provider in providers where provider.hasItemConformingToTypeIdentifier(urlTypeID) {
            if let url = await loadWebURL(from: provider, typeIdentifier: urlTypeID) {
                return url
            }
        }

        // Pass 2: Fall back to plain text containing an http/https link.
        for provider in providers where provider.hasItemConformingToTypeIdentifier(textTypeID) {
            if let url = await loadWebURL(from: provider, typeIdentifier: textTypeID) {
                return url
            }
        }

        return nil
    }

    private func loadWebURL(from provider: NSItemProvider, typeIdentifier: String) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { item, _ in
                let url = Self.extractWebURL(from: item)
                continuation.resume(returning: url)
            }
        }
    }

    nonisolated private static func extractWebURL(from item: Any?) -> URL? {
        if let url = item as? URL {
            return validatedWebURL(url)
        }
        if let nsURL = item as? NSURL, let url = nsURL as URL? {
            return validatedWebURL(url)
        }
        if let text = item as? String {
            return detectWebURL(in: text)
        }
        if let data = item as? Data,
           let text = String(data: data, encoding: .utf8) {
            return detectWebURL(in: text)
        }
        return nil
    }

    nonisolated private static func detectWebURL(in text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = URL(string: trimmed), let valid = validatedWebURL(direct) {
            return valid
        }

        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        let matches = detector.matches(in: trimmed, options: [], range: range)
        for match in matches {
            if let url = match.url, let valid = validatedWebURL(url) {
                return valid
            }
        }
        return nil
    }

    nonisolated private static func validatedWebURL(_ url: URL) -> URL? {
        guard let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else {
            return nil
        }
        return url
    }

    // MARK: - Containing App Handoff & Completion

    private func scheduleAutoOpen() {
        autoOpenWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, !self.hasCompleted, !self.didAttemptOpen else { return }
            self.didAttemptOpen = true
            if let importURL = URL(string: "\(AppConfig.urlScheme)://import"),
               self.openContainingApp(url: importURL) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                    self?.completeExtension()
                }
            }
        }
        autoOpenWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: workItem)
    }

    /// Safely traverses the responder chain to ask the host application to open Hearth's custom URL
    /// without referencing extension-unavailable application-opening APIs directly.
    @discardableResult
    private func openContainingApp(url: URL) -> Bool {
        let openWithOptionsSelector = NSSelectorFromString("openURL:options:completionHandler:")
        let legacyOpenSelector = NSSelectorFromString("openURL:")

        var responder: UIResponder? = self
        while let current = responder {
            if current.responds(to: openWithOptionsSelector) {
                let imp: IMP? = current.method(for: openWithOptionsSelector)
                if let imp {
                    typealias OpenWithOptionsFunc = @convention(c) (
                        AnyObject,
                        Selector,
                        NSURL,
                        NSDictionary,
                        (@convention(block) (Bool) -> Void)?
                    ) -> Void
                    let function = unsafeBitCast(imp, to: OpenWithOptionsFunc.self)
                    function(current, openWithOptionsSelector, url as NSURL, [:], nil)
                    return true
                }
            } else if current.responds(to: legacyOpenSelector) {
                _ = current.perform(legacyOpenSelector, with: url)
                return true
            }
            responder = current.next
        }

        extensionContext?.open(url, completionHandler: nil)
        return false
    }

    @objc private func handleDoneTapped() {
        autoOpenWorkItem?.cancel()
        if savedURL != nil, !didAttemptOpen, let importURL = URL(string: "\(AppConfig.urlScheme)://import") {
            didAttemptOpen = true
            _ = openContainingApp(url: importURL)
        }
        completeExtension()
    }

    private func completeExtension() {
        guard !hasCompleted else { return }
        hasCompleted = true
        autoOpenWorkItem?.cancel()

        UIView.animate(
            withDuration: 0.2,
            animations: {
                self.dimView.alpha = 0
                self.cardView.alpha = 0
                self.cardView.transform = CGAffineTransform(translationX: 0, y: 12).scaledBy(x: 0.96, y: 0.96)
            },
            completion: { _ in
                self.extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
            }
        )
    }

    // MARK: - Typography

    private static func serifTitleFont() -> UIFont {
        let baseDescriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .title2)
        if let serifDescriptor = baseDescriptor.withDesign(.serif)?.withSymbolicTraits(.traitBold) {
            return UIFont(descriptor: serifDescriptor, size: 0)
        }
        if let serifDescriptor = baseDescriptor.withDesign(.serif) {
            return UIFont(descriptor: serifDescriptor, size: 0)
        }
        return UIFont.preferredFont(forTextStyle: .title2)
    }
}
