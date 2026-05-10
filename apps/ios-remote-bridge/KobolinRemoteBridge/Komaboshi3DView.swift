import SwiftUI
import WebKit

struct Komaboshi3DView: UIViewRepresentable {
    let shakeToken: Int
    private let viewerScheme = "komaboshi-viewer"

    func makeCoordinator() -> Coordinator {
        Coordinator(shakeToken: shakeToken)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.setURLSchemeHandler(
            KomaboshiViewerSchemeHandler(),
            forURLScheme: viewerScheme
        )

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.isUserInteractionEnabled = false

        loadViewer(in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.shakeToken != shakeToken else {
            return
        }

        context.coordinator.shakeToken = shakeToken
        webView.evaluateJavaScript("window.applyShake && window.applyShake(1.0);")
    }

    private func loadViewer(in webView: WKWebView) {
        guard let viewerURL = URL(string: "\(viewerScheme)://local/viewer.html") else {
            return
        }

        webView.load(URLRequest(url: viewerURL))
    }

    final class Coordinator {
        var shakeToken: Int

        init(shakeToken: Int) {
            self.shakeToken = shakeToken
        }
    }
}

private final class KomaboshiViewerSchemeHandler: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard
            let url = urlSchemeTask.request.url,
            let resource = resourceURL(for: url),
            let data = try? Data(contentsOf: resource)
        else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        let response = URLResponse(
            url: url,
            mimeType: mimeType(for: resource),
            expectedContentLength: data.count,
            textEncodingName: nil
        )

        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
    }

    private func resourceURL(for url: URL) -> URL? {
        let fileName = url.lastPathComponent.isEmpty ? "viewer.html" : url.lastPathComponent
        return Bundle.main.url(
            forResource: (fileName as NSString).deletingPathExtension,
            withExtension: (fileName as NSString).pathExtension,
            subdirectory: "KomaboshiViewer"
        )
    }

    private func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "html":
            return "text/html"
        case "js":
            return "text/javascript"
        case "glb":
            return "model/gltf-binary"
        default:
            return "application/octet-stream"
        }
    }
}
