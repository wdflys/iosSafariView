//
//  ViewController.swift
//  WebFullScreen
//
//  全屏 WKWebView（就是 Safari 的网页内核）。
//  - 启动自动打开保存的网址
//  - 前台保持屏幕常亮（isIdleTimerDisabled）
//  - 三指长按 = 设置菜单；三指双击 = 刷新
//

import UIKit
import WebKit

final class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {

    // MARK: - 本地保存的键
    private enum Keys {
        static let homeURL = "wfs.homeURL"
        static let keepAwake = "wfs.keepAwake"
    }

    private let defaults = UserDefaults.standard
    private var webView: WKWebView!
    private var spinner: UIActivityIndicatorView!

    // MARK: - 防休眠开关（默认开）
    private var keepAwake: Bool {
        get {
            if defaults.object(forKey: Keys.keepAwake) == nil { return true }
            return defaults.bool(forKey: Keys.keepAwake)
        }
        set { defaults.set(newValue, forKey: Keys.keepAwake) }
    }

    // 隐藏状态栏，做到真正全屏
    override var prefersStatusBarHidden: Bool { return true }
    override var prefersHomeIndicatorAutoHidden: Bool { return true }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black

        setupWebView()
        setupGestures()
        loadHomeURL()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applyKeepAwake()

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification,
                                               object: nil)
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(appWillResignActive),
                                               name: UIApplication.willResignActiveNotification,
                                               object: nil)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = false
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func appDidBecomeActive() {
        applyKeepAwake()
    }

    @objc private func appWillResignActive() {
        UIApplication.shared.isIdleTimerDisabled = false
    }

    /// 只有 app 在前台并且开关打开时才禁止休眠
    private func applyKeepAwake() {
        let shouldKeep = keepAwake && UIApplication.shared.applicationState == .active
        UIApplication.shared.isIdleTimerDisabled = shouldKeep
    }

    // MARK: - 界面搭建

    private func setupWebView() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.allowsLinkPreview = false
        web.backgroundColor = UIColor.black
        web.isOpaque = true
        web.scrollView.backgroundColor = UIColor.black
        // 不要在刘海/状态栏区域自动缩进，保证满屏
        web.scrollView.contentInsetAdjustmentBehavior = .never
        view.addSubview(web)

        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        webView = web

        let spin: UIActivityIndicatorView
        if #available(iOS 13.0, *) {
            spin = UIActivityIndicatorView(style: .large)
        } else {
            spin = UIActivityIndicatorView(activityIndicatorStyle: .whiteLarge)
        }
        spin.translatesAutoresizingMaskIntoConstraints = false
        spin.color = UIColor.white
        spin.hidesWhenStopped = true
        view.addSubview(spin)
        NSLayoutConstraint.activate([
            spin.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spin.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        spinner = spin
    }

    private func setupGestures() {
        // 三指长按：设置菜单
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.numberOfTouchesRequired = 3
        longPress.minimumPressDuration = 0.6
        longPress.cancelsTouchesInView = false
        view.addGestureRecognizer(longPress)

        // 三指双击：刷新
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTouchesRequired = 3
        doubleTap.numberOfTapsRequired = 2
        doubleTap.cancelsTouchesInView = false
        view.addGestureRecognizer(doubleTap)
    }

    // MARK: - 网址

    private func loadHomeURL() {
        if let saved = defaults.string(forKey: Keys.homeURL),
           let url = normalizedURL(from: saved) {
            load(url)
        } else {
            // 第一次打开，先让用户填网址
            promptForURL(isFirstTime: true)
        }
    }

    /// 用户可能只输了 example.com，这里补上协议头
    private func normalizedURL(from raw: String) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        let candidates: [String]
        if text.contains("://") {
            candidates = [text]
        } else {
            candidates = ["https://" + text, "http://" + text]
        }

        for candidate in candidates {
            if let url = URL(string: candidate),
               let host = url.host, !host.isEmpty {
                return url
            }
        }
        return nil
    }

    private func load(_ url: URL) {
        spinner.startAnimating()
        let request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30)
        webView.load(request)
    }

    // MARK: - 手势响应

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        showMenu()
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if webView.url == nil {
            loadHomeURL()
        } else {
            webView.reload()
        }
    }

    // MARK: - 设置菜单

    private func showMenu() {
        let sheet = UIAlertController(title: "设置", message: nil, preferredStyle: .actionSheet)

        sheet.addAction(UIAlertAction(title: "修改网址", style: .default) { [weak self] _ in
            self?.promptForURL(isFirstTime: false)
        })

        let sleepTitle = keepAwake ? "防休眠：已开启（点这里关闭）" : "防休眠：已关闭（点这里开启）"
        sheet.addAction(UIAlertAction(title: sleepTitle, style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.keepAwake = !self.keepAwake
            self.applyKeepAwake()
        })

        sheet.addAction(UIAlertAction(title: "重新加载", style: .default) { [weak self] _ in
            self?.webView.reload()
        })

        sheet.addAction(UIAlertAction(title: "回到首页网址", style: .default) { [weak self] _ in
            self?.loadHomeURL()
        })

        sheet.addAction(UIAlertAction(title: "取消", style: .cancel, handler: nil))

        // iPad 上 actionSheet 必须给锚点，否则会崩
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            pop.permittedArrowDirections = []
        }
        present(sheet, animated: true, completion: nil)
    }

    private func promptForURL(isFirstTime: Bool) {
        let title = isFirstTime ? "请输入要全屏打开的网址" : "修改网址"
        let alert = UIAlertController(title: title,
                                      message: "例如 https://www.example.com",
                                      preferredStyle: .alert)

        alert.addTextField { [weak self] textField in
            textField.placeholder = "https://"
            textField.keyboardType = .URL
            textField.autocapitalizationType = .none
            textField.autocorrectionType = .no
            textField.clearButtonMode = .whileEditing
            textField.text = self?.defaults.string(forKey: Keys.homeURL) ?? ""
        }

        alert.addAction(UIAlertAction(title: "取消", style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: "保存并打开", style: .default) { [weak self, weak alert] _ in
            guard let self = self else { return }
            let raw = alert?.textFields?.first?.text ?? ""
            guard let url = self.normalizedURL(from: raw) else {
                self.showToast("网址不对，请重新输入")
                return
            }
            self.defaults.set(url.absoluteString, forKey: Keys.homeURL)
            self.load(url)
        })

        present(alert, animated: true, completion: nil)
    }

    private func showToast(_ text: String) {
        let alert = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default, handler: nil))
        present(alert, animated: true, completion: nil)
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        spinner.startAnimating()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        spinner.stopAnimating()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()

        let failing = webView.url?.absoluteString ?? (defaults.string(forKey: Keys.homeURL) ?? "")
        let html = """
        <!DOCTYPE html>
        <html><head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
        body{margin:0;height:100vh;background:#111;color:#eee;
             font-family:-apple-system,"PingFang SC",sans-serif;
             display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:24px;}
        .t{font-size:20px;font-weight:600;margin-bottom:12px;}
        .u{font-size:13px;color:#888;word-break:break-all;margin-bottom:20px;}
        .h{font-size:14px;color:#aaa;line-height:1.8;}
        </style></head>
        <body>
          <div class="t">网页打不开</div>
          <div class="u">\(failing)</div>
          <div class="h">
            三指双击：重新加载<br>
            三指长按：修改网址
          </div>
        </body></html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }

    // MARK: - WKUIDelegate

    /// 页面里 window.open / target=_blank 时，就在当前窗口打开
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
        present(alert, animated: true, completion: nil)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true, completion: nil)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = defaultText
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "好", style: .default) { [weak alert] _ in
            completionHandler(alert?.textFields?.first?.text)
        })
        present(alert, animated: true, completion: nil)
    }
}
