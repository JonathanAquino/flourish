import UIKit
import SwiftUI

// Observe the beginning of any key touch without taking the gesture from SwiftUI.
private final class TouchObserver: UIGestureRecognizer {
    var began: (() -> Void)?
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        began?()
        state = .failed
    }
}

final class KeyboardViewController: UIInputViewController, Document {
    private var heightRule: NSLayoutConstraint?
    private lazy var session = KeyboardSession(document:self,store:LocalStore(
        file:URL.applicationSupportDirectory.appending(path:"Private/learning.plist")))
    var beforeCursor: String { textDocumentProxy.documentContextBeforeInput ?? "" }
    var afterCursor: String { textDocumentProxy.documentContextAfterInput ?? "" }
    var documentID: UUID { textDocumentProxy.documentIdentifier }
    var selectedText: String? { textDocumentProxy.selectedText }
    var selected: Bool { selectedText?.isEmpty == false }
    var allowsWordSpacing:Bool {
        switch textDocumentProxy.keyboardType {
        case .URL, .emailAddress, .numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad: return false
        default: return true
        }
    }
    var allowsCaseEdits:Bool {
        switch textDocumentProxy.keyboardType {
        case .URL, .emailAddress, .twitter, .webSearch, .asciiCapable: return false
        default: return true
        }
    }
    func insert(_ text:String) { textDocumentProxy.insertText(text) }
    func delete() { textDocumentProxy.deleteBackward() }
    func nextKeyboard() { advanceToNextInputMode() }
    private func attachBoard() {
        session.layoutChanged = { [weak self] in
            guard let self else { return }
            self.heightRule?.constant = self.preferredHeight
        }
        let host = UIHostingController(rootView:Board(controller:session))
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        let observer = TouchObserver(target:nil,action:nil)
        observer.cancelsTouchesInView = false
        observer.delaysTouchesBegan = false
        observer.delaysTouchesEnded = false
        observer.began = { [weak self] in self?.session.touchBegan() }
        host.view.addGestureRecognizer(observer)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo:view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo:view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo:view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo:view.trailingAnchor)
        ])
        host.didMove(toParent:self)
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        session.reloadSettings()
        updateOrientation()
        heightRule?.constant = preferredHeight
        if !children.contains(where: { $0 is UIHostingController<Board> }) { attachBoard() }
        if heightRule == nil {
            heightRule = view.heightAnchor.constraint(equalToConstant:preferredHeight)
            heightRule?.priority = .defaultHigh
            heightRule?.isActive = true
        }
    }
    override func viewDidAppear(_ animated:Bool) {
        super.viewDidAppear(animated)
        session.refresh()
        session.warmModel()
    }
    override func selectionDidChange(_ textInput:UITextInput?) {
        super.selectionDidChange(textInput)
        Task { @MainActor [weak self] in self?.session.refresh() }
    }
    override func textDidChange(_ textInput:UITextInput?) {
        super.textDidChange(textInput)
        Task { @MainActor [weak self] in self?.session.refresh() }
    }
    private func updateOrientation() {
        // Use the phone width, not the keyboard view’s own aspect ratio.
        let phone = traitCollection.userInterfaceIdiom == .phone
        let width = view.bounds.width
        session.setLandscape(phone && (width > 0 ? width >= 550 : traitCollection.verticalSizeClass == .compact))
    }
    private var preferredHeight:CGFloat {
        let bounds = view.window?.windowScene?.screen.bounds
        return session.boardHeight(wide:view.bounds.width > 600,
                                   screenHeight:bounds.map { min($0.width,$0.height) })
    }
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateOrientation()
        heightRule?.constant = preferredHeight
        if session.needsGlobe != needsInputModeSwitchKey { session.needsGlobe = needsInputModeSwitchKey }
    }
    override func viewWillDisappear(_ animated:Bool) {
        session.close()
        super.viewWillDisappear(animated)
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        for child in children where child is UIHostingController<Board> {
            child.willMove(toParent:nil)
            child.view.removeFromSuperview()
            child.removeFromParent()
        }
    }
}
