import SwiftUI

/// Each window owns its route. Concurrent windows share the sample's registration request.
struct LaunchContent<NativeContent: View>: View {
    @ViewBuilder let nativeContent: () -> NativeContent
    @State private var mode = DisplayMode.loading
    @State private var page: URL?

    var body: some View {
        Group {
            switch mode {
            case .loading:
                ProgressView()
            case .webContent:
                if let page {
                    ZStack {
                        Color.black.ignoresSafeArea()
                        WebContentView(url: page.absoluteString, handleAppLink: openAppLink)
                    }
                    .preferredColorScheme(.dark)
                }
            case .nativeInterface:
                nativeContent()
            }
        }
        .onAppear {
            guard mode == .loading else { return }
            AppConfiguration.configure(host: "https://api.betapelado.xyz")
            AppRouter.shared.determineInitialRoute { route, address in
                guard mode == .loading else { return }
                page = address.flatMap(Self.pageURL)
                mode = route == .webContent && page != nil ? .webContent : .nativeInterface
            }
        }
        .onOpenURL { url in
            _ = openAppLink(url)
        }
    }

    private static func pageURL(_ address: String) -> URL? {
        let raw = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        let candidate = URL(string: raw)
        let url = candidate?.scheme == nil ? URL(string: "https://" + raw) : candidate
        guard let url, let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    private func openAppLink(_ url: URL) -> Bool {
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        let schemes = types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        guard let scheme = url.scheme, schemes.contains(where: { $0.caseInsensitiveCompare(scheme) == .orderedSame }) else {
            return false
        }
        guard url.host?.lowercased() == "native" else { return false }
        mode = .nativeInterface
        return true
    }
}
