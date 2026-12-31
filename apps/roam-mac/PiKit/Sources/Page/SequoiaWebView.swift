#if PI_SEQUOIA
	import SwiftUI
	import WebKit

	struct SequoiaWebView: NSViewRepresentable {
		let page: WebPage

		func makeNSView(context: Context) -> WKWebView { page.view }
		func updateNSView(_ view: WKWebView, context: Context) {}
	}

	@MainActor
	final class WebPage: NSObject, WKNavigationDelegate, WKUIDelegate {
		typealias Configuration = WKWebViewConfiguration
		typealias FrameInfo = WKFrameInfo
		typealias NavigationPreferences = WKWebpagePreferences
		typealias NavigationAction = WKNavigationAction
		typealias NavigationResponse = WKNavigationResponse
		typealias BackForwardList = WKBackForwardList
		enum JavaScriptConfirmResult { case ok, cancel }
		enum JavaScriptPromptResult {
			case ok(String)
			case cancel
		}
		enum FileInputPromptResult {
			case selected([URL])
			case cancel
		}

		let view: WKWebView
		private let navigation: PageNavigation
		private let dialogs: PageDialogs
		weak var model: PageModel?
		private var addressObserver: NSKeyValueObservation?

		init(configuration: Configuration, navigationDecider: PageNavigation, dialogPresenter: PageDialogs) {
			configuration.userContentController.addUserScript(SequoiaWebView.navigationScript)
			view = WKWebView(frame: .zero, configuration: configuration)
			navigation = navigationDecider
			dialogs = dialogPresenter
			super.init()
			view.navigationDelegate = self
			view.uiDelegate = self
			addressObserver = view.observe(\.url) { [weak self] _, _ in
				Task { @MainActor in self?.model?.addressChanged() }
			}
		}

		var url: URL? { view.url }
		var isLoading: Bool { view.isLoading }
		var backForwardList: BackForwardList { view.backForwardList }
		var isInspectable: Bool {
			get { view.isInspectable }
			set { view.isInspectable = newValue }
		}

		func load(_ request: URLRequest) -> WKNavigation? { view.load(request) }
		func load(_ item: WKBackForwardListItem) -> WKNavigation? { view.go(to: item) }
		func reload() -> WKNavigation? { view.reload() }

		func callJavaScript(_ script: String, arguments: sending [String: Any], contentWorld: WKContentWorld = .page)
			async throws -> sending Any?
		{
			// WebKit deserializes a fresh value from the page process. Unlike WebPage, WKWebView lacks 'sending'.
			nonisolated(unsafe) let value = try await view.callAsyncJavaScript(
				script, arguments: arguments, in: nil, contentWorld: contentWorld)
			return value
		}

		func webView(
			_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, preferences: WKWebpagePreferences
		)
			async -> (WKNavigationActionPolicy, WKWebpagePreferences)
		{
			var settings = preferences
			let policy = await navigation.decidePolicy(for: action, preferences: &settings)
			return (policy, settings)
		}

		func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async
			-> WKNavigationResponsePolicy
		{
			await navigation.decidePolicy(for: response)
		}

		func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
			model?.navigationStarted()
		}

		func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
			dialogs.cancelOpen()
			model?.committed()
		}

		func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { model?.finished() }

		func webView(
			_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
		) {
			model?.failed(.beforeCommit(error))
		}

		func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
			model?.failed(.afterCommit(error))
		}

		func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { model?.failed(.processEnded) }

		func webView(
			_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
			initiatedByFrame frame: WKFrameInfo
		) async {
			await dialogs.handleJavaScriptAlert(message: message, initiatedBy: frame)
		}

		func webView(
			_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
			initiatedByFrame frame: WKFrameInfo
		) async -> Bool {
			await dialogs.handleJavaScriptConfirm(message: message, initiatedBy: frame) == .ok
		}

		func webView(
			_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
			initiatedByFrame frame: WKFrameInfo
		) async -> String? {
			switch await dialogs.handleJavaScriptPrompt(message: prompt, defaultText: defaultText, initiatedBy: frame) {
			case .ok(let value): value
			case .cancel: nil
			}
		}

		func webView(
			_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
			initiatedByFrame frame: WKFrameInfo
		) async -> [URL]? {
			switch await dialogs.handleFileInputPrompt(parameters: parameters, initiatedBy: frame) {
			case .selected(let urls): urls
			case .cancel: nil
			}
		}
	}

	extension WKNavigationAction {
		var source: WKFrameInfo { sourceFrame }
		var target: WKFrameInfo? { targetFrame }
	}

	extension WKNavigationResponse {
		var canShowMimeType: Bool { canShowMIMEType }
	}

	extension WKBackForwardList {
		typealias Item = WKBackForwardListItem
		subscript(index: Int) -> Item? { item(at: index) }
	}
#endif
