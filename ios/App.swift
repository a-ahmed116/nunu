import UIKit
import WebKit

private let home = URL(string: "https://nunuapp.amrdarwish.dev/")!

/// The web app asks for the screen with `navigator.wakeLock`, which iOS only has from 16.4 and not in every web view.
/// This app holds the screen itself for as long as it is open, so the request can always be granted.
private let wakeLockScript = """
Object.defineProperty(navigator, "wakeLock", {
  configurable: true,
  value: {
    request: async () => Object.assign(new EventTarget(), { type: "screen", released: false, release: async () => undefined }),
  },
});
"""

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
  func application(
    _ application: UIApplication,
    configurationForConnecting session: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
    configuration.delegateClass = SceneDelegate.self
    return configuration
  }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
    guard let scene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: scene)
    window.rootViewController = WebViewController()
    window.makeKeyAndVisible()
    self.window = window
  }

  func sceneDidBecomeActive(_ scene: UIScene) {
    UIApplication.shared.isIdleTimerDisabled = true
    NSLog("Nunu: screen held awake: %@", UIApplication.shared.isIdleTimerDisabled ? "yes" : "no")
  }
}

final class WebViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
  private var webView: WKWebView!
  private let offline = UILabel()

  override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

  override func viewDidLoad() {
    super.viewDidLoad()
    let ground = UIColor(red: 0x1B / 255, green: 0x10 / 255, blue: 0x30 / 255, alpha: 1)
    view.backgroundColor = ground

    let configuration = WKWebViewConfiguration()
    configuration.allowsInlineMediaPlayback = true
    configuration.mediaTypesRequiringUserActionForPlayback = []
    configuration.userContentController.addUserScript(
      WKUserScript(source: wakeLockScript, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    )
    webView = WKWebView(frame: view.bounds, configuration: configuration)
    webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    webView.navigationDelegate = self
    webView.uiDelegate = self
    webView.isOpaque = false
    webView.backgroundColor = ground
    webView.scrollView.contentInsetAdjustmentBehavior = .never
    webView.scrollView.bounces = false
    view.addSubview(webView)

    offline.text = "لا يوجد اتصال بالإنترنت. نحاول مرة أخرى…\nNo internet. Trying again…"
    offline.numberOfLines = 0
    offline.textAlignment = .center
    offline.textColor = .white
    offline.font = .preferredFont(forTextStyle: .headline)
    offline.frame = view.bounds.insetBy(dx: 24, dy: 0)
    offline.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    offline.isHidden = true
    view.addSubview(offline)

    webView.load(URLRequest(url: home))
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    offline.isHidden = true
    NSLog("Nunu: loaded %@", webView.url?.absoluteString ?? "nothing")
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
    guard (error as NSError).code != NSURLErrorCancelled else { return }
    NSLog("Nunu: load failed: %@", error.localizedDescription)
    offline.isHidden = false
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
      self?.webView.load(URLRequest(url: home))
    }
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    webView.reload()
  }

  func webView(
    _ webView: WKWebView,
    decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    guard action.navigationType == .linkActivated, let url = action.request.url, url.host != home.host else {
      return decisionHandler(.allow)
    }
    UIApplication.shared.open(url)
    decisionHandler(.cancel)
  }

  func webView(
    _ webView: WKWebView,
    requestMediaCapturePermissionFor origin: WKSecurityOrigin,
    initiatedByFrame frame: WKFrameInfo,
    type: WKMediaCaptureType,
    decisionHandler: @escaping (WKPermissionDecision) -> Void
  ) {
    decisionHandler(origin.protocol == "https" && origin.host == home.host ? .grant : .deny)
  }
}
