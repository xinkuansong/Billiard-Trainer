import SwiftUI

private struct CueLanguageKey: EnvironmentKey {
    static let defaultValue = CueLanguage.simplified
}

extension EnvironmentValues {
    var cueLanguage: CueLanguage {
        get { self[CueLanguageKey.self] }
        set { self[CueLanguageKey.self] = newValue }
    }
}

extension View {
    /// A tab with a hidden title supplies no parent name. Keep UIKit's own
    /// pop action and localize only the generic back item on its first push.
    @ViewBuilder
    func cueBackFromUntitledTab(_ language: CueLanguage, enabled: Bool = true) -> some View {
        #if DEBUG
        background {
            if enabled && language != .simplified {
                CueLocalizedBackItem(label: language.text(.back))
                    .frame(width: 0, height: 0)
            }
        }
        #else
        self
        #endif
    }
}

#if DEBUG
struct CueLanguageEnvironment: ViewModifier {
    @Environment(AppRouter.self) private var router
    @AppStorage(CueLanguage.preferenceKey) private var selection = CueLanguage.system
    @State private var preferred = Locale.preferredLanguages
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        let language = CueLanguage.resolve(selection, preferred: preferred)
        return content
            .environment(\.cueLanguage, language)
            .onChange(of: language) { _, next in
                // Both routes can temporarily point to the same session during dismissal.
                (router.minimizedTrainingVM ?? router.activeTrainingVM)?.restLanguageChanged(next)
                Task { await TrainingReminderScheduler.shared.refreshLanguage() }
            }
            .onChange(of: phase) { _, next in
                if next == .active { preferred = Locale.preferredLanguages }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
                preferred = Locale.preferredLanguages
            }
    }
}
#endif

#if DEBUG
/// Supply only the previous item's native back-button metadata. UIKit still owns the
/// pop action, interactive gesture and history menu, and the previous title is unchanged.
struct CueLocalizedBackItem: UIViewControllerRepresentable {
    let label: String

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.label = label
        controller.refresh()
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.restore()
    }

    final class Controller: UIViewController {
        var label = ""
        private weak var previous: UINavigationItem?
        private var original: UIBarButtonItem?
        private var installed: UIBarButtonItem?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let item = navigationController?.navigationBar.backItem else { return }
            if previous !== item {
                restore()
                previous = item
            }
            refresh()
        }

        func refresh() {
            guard let previous, navigationController?.navigationBar.backItem === previous else { return }
            if let installed, previous.backBarButtonItem === installed {
                installed.accessibilityLabel = label
                return
            }
            original = previous.backBarButtonItem
            let back = UIBarButtonItem(title: "", style: .plain, target: nil, action: nil)
            back.accessibilityLabel = label
            installed = back
            previous.backBarButtonItem = back
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            restore()
        }

        func restore() {
            if let installed, previous?.backBarButtonItem === installed {
                previous?.backBarButtonItem = original
            }
            installed = nil
            original = nil
            previous = nil
        }
    }
}
#endif
