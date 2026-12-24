import AnyColourCore
import Foundation
import Observation
import WebKit

#if canImport(AppKit)
    import AppKit
#else
    import UIKit
#endif

/// Where the one web page on the board lives.
@MainActor
@Observable
final class WebStage {
    var visit: WebVisit?
    /// Fetches a page. Replaced in tests, which stay off the network.
    @ObservationIgnored var load: @MainActor (WKWebView, URL) -> Void = { $0.load(URLRequest(url: $1)) }
    /// Hands an address to the person's own browser. Replaced in tests.
    @ObservationIgnored var openInBrowser: @MainActor (URL) -> Void = { url in
        #if canImport(AppKit)
            NSWorkspace.shared.open(url)
        #else
            UIApplication.shared.open(url)
        #endif
    }
}

/// A web page showing on a link card. It is kept apart from everything else: it can store nothing for next time, read
/// no files and send the app no messages.
@MainActor
@Observable
final class WebVisit: NSObject {
    /// The card it is shown on.
    let item: UUID
    /// Where that card points, as written on it.
    let address: String
    let view: WKWebView
    private(set) var isLoading = false
    /// Why there is nothing to see.
    private(set) var problem: String?
    /// Where the page came from, for people to judge it by.
    private(set) var host: String

    private let start: URL
    @ObservationIgnored private var pass = TapPass()
    private let load: @MainActor (WKWebView, URL) -> Void
    private let openInBrowser: @MainActor (URL) -> Void

    init(item: UUID, address: String, url: URL, stage: WebStage) {
        (self.item, self.address, start) = (item, address, url)
        (load, openInBrowser) = (stage.load, stage.openInBrowser)
        host = url.host() ?? address
        view = WKWebView(frame: .zero, configuration: Self.configuration)
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsLinkPreview = false
        load(view, url)
    }

    static var configuration: WKWebViewConfiguration {
        let settings = WKWebViewConfiguration()
        settings.websiteDataStore = .nonPersistent()
        settings.preferences.javaScriptCanOpenWindowsAutomatically = false
        settings.mediaTypesRequiringUserActionForPlayback = .all
        #if os(iOS)
            settings.allowsInlineMediaPlayback = true
        #endif
        return settings
    }

    /// Notes a touch or click on the page, which may open a window.
    func tapped() { pass.tap(at: ProcessInfo.processInfo.systemUptime) }

    func reload() {
        // A page that never arrived has nothing to reload.
        if WebPolicy.isWeb(view.url), problem == nil { view.reload() } else { load(view, start) }
    }

    func openPage() { openInBrowser(view.url.flatMap { WebPolicy.isWeb($0) ? $0 : nil } ?? start) }

    /// Unloads the page now, rather than when the system gets round to it, so that nothing goes on playing.
    func end() {
        view.navigationDelegate = nil
        view.uiDelegate = nil
        view.stopLoading()
        view.loadHTMLString("", baseURL: nil)
        view.removeFromSuperview()
    }

    private func show(failure error: any Error) {
        isLoading = false
        // Stopped, or given up for another page.
        if (error as? URLError)?.code == .cancelled { return }
        problem = "This page could not be shown."
    }
}

extension WebVisit: WKNavigationDelegate {
    func webView(
        _: WKWebView, decidePolicyFor action: WKNavigationAction,
        decisionHandler: @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        // A new window is allowed as far as `createWebViewWith`, which hands it to the browser.
        let place: WebPolicy.Place = action.targetFrame?.isMainFrame == false ? .frame : .page
        let verdict = WebPolicy.verdict(on: action.request.url, in: place)
        decisionHandler(verdict == .show && !action.shouldPerformDownload ? .allow : .cancel)
    }

    func webView(
        _: WKWebView, decidePolicyFor response: WKNavigationResponse,
        decisionHandler: @MainActor (WKNavigationResponsePolicy) -> Void
    ) {
        decisionHandler(response.canShowMIMEType ? .allow : .cancel)
    }

    func webView(_: WKWebView, didStartProvisionalNavigation _: WKNavigation?) { (isLoading, problem) = (true, nil) }

    func webView(_ view: WKWebView, didCommit _: WKNavigation?) { host = view.url?.host() ?? host }

    func webView(_: WKWebView, didFinish _: WKNavigation?) { isLoading = false }

    func webView(_: WKWebView, didFail _: WKNavigation?, withError error: any Error) { show(failure: error) }

    func webView(_: WKWebView, didFailProvisionalNavigation _: WKNavigation?, withError error: any Error) {
        show(failure: error)
    }

    func webViewWebContentProcessDidTerminate(_: WKWebView) {
        (isLoading, problem) = (false, "This page stopped working.")
    }
}

extension WebVisit: WKUIDelegate {
    func webView(
        _: WKWebView, createWebViewWith _: WKWebViewConfiguration, for action: WKNavigationAction,
        windowFeatures _: WKWindowFeatures
    ) -> WKWebView? {
        let allowed = pass.use(at: ProcessInfo.processInfo.systemUptime)
        if let url = action.request.url,
            WebPolicy.verdict(on: url, in: .newWindow(afterTap: allowed)) == .browser
        {
            openInBrowser(url)
        }
        return nil
    }

    func webView(
        _: WKWebView, requestMediaCapturePermissionFor _: WKSecurityOrigin, initiatedByFrame _: WKFrameInfo,
        type _: WKMediaCaptureType, decisionHandler: @MainActor (WKPermissionDecision) -> Void
    ) { decisionHandler(.deny) }
}
