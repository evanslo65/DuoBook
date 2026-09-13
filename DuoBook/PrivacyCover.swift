import SwiftUI
import UIKit

/// Keeps the lock and switcher cover above the window's ledger, sheets and alert content.
struct PrivacyCover: UIViewRepresentable {
    let access: LedgerAccess
    let locked: Bool

    func makeUIView(context: Context) -> SceneView { SceneView(access: access) }

    func updateUIView(_ view: SceneView, context: Context) { view.update(locked: locked) }

    static func dismantleUIView(_ view: SceneView, coordinator: ()) { view.removeCover() }

    final class SceneView: UIView {
        private let access: LedgerAccess
        private weak var ledgerWindow: UIWindow?
        private var cover: UIWindow?
        private var switcherView: UIView?
        private var isActive = false

        init(access: LedgerAccess) {
            self.access = access
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            removeCover()
            guard let window, let scene = window.windowScene else { return }

            let cover = UIWindow(windowScene: scene)
            cover.windowLevel = .alert + 1
            let lockScreen = UIHostingController(rootView: LedgerLockScreen(access: access))
            let container = UIViewController()
            cover.rootViewController = container
            container.view.accessibilityViewIsModal = true
            container.addChild(lockScreen)
            lockScreen.view.frame = container.view.bounds
            lockScreen.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.view.addSubview(lockScreen.view)
            lockScreen.didMove(toParent: container)

            let switcherView = UIView(frame: container.view.bounds)
            switcherView.backgroundColor = .systemBackground
            switcherView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.view.addSubview(switcherView)

            self.ledgerWindow = window
            self.cover = cover
            self.switcherView = switcherView
            isActive = scene.activationState == .foregroundActive
            update(locked: !access.isUnlocked)

            NotificationCenter.default.addObserver(self, selector: #selector(conceal),
                                                   name: UIScene.willDeactivateNotification, object: scene)
            NotificationCenter.default.addObserver(self, selector: #selector(background),
                                                   name: UIScene.didEnterBackgroundNotification, object: scene)
            NotificationCenter.default.addObserver(self, selector: #selector(reveal),
                                                   name: UIScene.didActivateNotification, object: scene)
        }

        func update(locked: Bool) {
            let shouldCover = locked || !isActive
            switcherView?.isHidden = isActive
            ledgerWindow?.accessibilityElementsHidden = shouldCover
            // Keep keyboard focus with the ledger window while the cover is visible.
            cover?.isHidden = !shouldCover
        }

        func removeCover() {
            NotificationCenter.default.removeObserver(self)
            ledgerWindow?.accessibilityElementsHidden = false
            cover?.isHidden = true
            cover = nil
            switcherView = nil
        }

        @objc private func conceal() {
            isActive = false
            update(locked: !access.isUnlocked)
        }

        @objc private func background() { access.background() }

        @objc private func reveal() {
            access.resume()
            isActive = true
            update(locked: !access.isUnlocked)
        }
    }
}

private struct LedgerLockScreen: View {
    let access: LedgerAccess

    var body: some View {
        ViewThatFits(in: .vertical) {
            LedgerLockContent(access: access)
            ScrollView { LedgerLockContent(access: access) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }
}

private struct LedgerLockContent: View {
    let access: LedgerAccess

    var body: some View {
        ContentUnavailableView {
            Label("DuoBook is Locked", systemImage: "lock")
        } description: {
            if let failure = access.unlockFailure {
                Text(failure)
            } else {
                Text("Unlock with Face ID, Touch ID, or your device passcode.")
            }
        } actions: {
            Button { Task { await access.unlock() } } label: {
                Text("Unlock").frame(minHeight: 44)
            }
                .disabled(access.isAuthenticating)
                .accessibilityIdentifier("ledger.unlock")
        }
    }
}
