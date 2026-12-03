import Foundation

guard let app = Bundle(url: URL(fileURLWithPath: CommandLine.arguments[1])) else {
    fatalError("Expected the built .app path")
}

let requests: [(String, [String])] = [
    ("en-US", ["en-US", "en"]), ("en-GB", ["en-GB"]), ("en-CA", ["en-CA"]),
    ("fr-CA", ["fr-CA"]), ("en-AU", ["en-AU"]), ("de-DE", ["de"]), ("fr-FR", ["fr"]),
    ("it-IT", ["it"]), ("nl-NL", ["nl"]), ("ja-JP", ["ja"]), ("ko-KR", ["ko"]),
    ("sv-SE", ["sv"]), ("da-DK", ["da"]), ("nb-NO", ["nb"]), ("fi-FI", ["fi"]),
    ("pt-BR", ["pt-BR"]), ("es-MX", ["es"]), ("ru-RU", ["en-US", "en"])
]

let development = app.developmentLocalization ?? "en"
let available = [development] + app.localizations.filter { $0 != "Base" && $0 != development }
for (preference, expected) in requests {
    // A single unsupported preference exercises Foundation’s development-language fallback.
    let target = Bundle.preferredLocalizations(from: available, forPreferences: [preference]).first
    guard let target, expected.contains(target) else {
        fatalError("\(preference) resolved to \(String(describing: target)), expected \(expected)")
    }
    guard let url = app.url(forResource: target, withExtension: "lproj"), let localized = Bundle(url: url) else {
        fatalError("Missing compiled localization for \(target)")
    }
    let greeting = localized.localizedString(forKey: "get_together", value: nil, table: nil)
    guard greeting != "get_together", !greeting.isEmpty else { fatalError("Missing greeting for \(target)") }
    print("\(preference) → \(target) · \(greeting)")
}
