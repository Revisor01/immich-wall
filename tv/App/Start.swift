import ImmichWallKern
import UIKit

@main
@MainActor
enum Start {
    static func main() {
        UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, NSStringFromClass(Anwendung.self), NSStringFromClass(Delegat.self))
    }
}

/// Sieht jede Eingabe der Fernbedienung, bevor sie eine Ansicht erreicht.
final class Anwendung: UIApplication {
    override func sendEvent(_ event: UIEvent) {
        if !Waechter.eins.schluckt(event) { super.sendEvent(event) }
    }
}

final class Delegat: UIResponder, UIApplicationDelegate {
    func application(_: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        #if DEBUG
        Probe.vorbereiten()
        #endif
        return true
    }
}

final class Szene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var wurzel: Wurzel?
    private var warHinten = false

    func scene(_ scene: UIScene, willConnectTo _: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let s = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: s), k = Wurzel()
        w.overrideUserInterfaceStyle = .dark
        w.rootViewController = k
        w.makeKeyAndVisible()
        window = w; wurzel = k
        let ziel = options.urlContexts.compactMap { Sprungziel($0.url) }.first
        k.oeffnen(ziel ?? (Modell.eins.fern.beimOeffnen ? .wandbild : nil))
    }

    func scene(_: UIScene, openURLContexts c: Set<UIOpenURLContext>) {
        warHinten = false
        wurzel?.oeffnen(c.compactMap { Sprungziel($0.url) }.first)
    }

    func sceneDidEnterBackground(_: UIScene) { warHinten = true }

    func sceneDidBecomeActive(_: UIScene) {
        Waechter.eins.eingabe()
        // Ein Link kommt vor diesem Aufruf und hat Vorrang.
        if warHinten, Modell.eins.fern.beimOeffnen { wurzel?.oeffnen(.wandbild) }
        warHinten = false
    }
}
