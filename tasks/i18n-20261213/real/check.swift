import AppKit
import WebKit

@MainActor final class Check: NSObject, WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.callAsyncJavaScript("""
        const pages = [...document.querySelectorAll('nav button')]
        if (!pages.length) throw Error("No navigation")
        for (const [index, page] of pages.entries()) {
          page.click()
          await new Promise(resolve=>setTimeout(resolve,80))
          if (page.getAttribute('aria-current')!='true') throw Error('Navigation failed')
          const frames = [...document.querySelectorAll('figure img')]
          if (frames.length !== 3) throw Error('Missing frames')
          for (const frame of frames) {
            await frame.decode()
            if (frame.naturalWidth*frame.naturalHeight !== 750*1334) throw Error('Bad dimensions')
          }
          frames[2].click()
          if (!document.querySelector('dialog').open || document.querySelector('dialog img').src!==frames[2].src) throw Error('Wrong original')
          document.querySelector('dialog button').click()
        }
        return pages.length*3
        """, arguments: [:], in:nil, in:.page) { result in
            switch result {
            case .success(let value): print("Verified images in WebKit:",value); exit(0)
            case .failure(let error): print(error); exit(1)
            }
        }
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let check = Check()
let view = WKWebView(frame: CGRect(x:0,y:0,width:1280,height:900))
view.navigationDelegate = check
let file = URL(fileURLWithPath: CommandLine.arguments[1])
view.loadFileURL(file,allowingReadAccessTo:file.deletingLastPathComponent())
DispatchQueue.main.asyncAfter(deadline:.now()+30) {print("WebKit timed out");exit(2)}
app.run()
