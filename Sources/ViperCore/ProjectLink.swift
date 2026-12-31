/// Public destinations only. Desktop clients open these after an explicit click.
package enum ProjectLink: String, CaseIterable, Sendable {
    case repository = "https://github.com/kaonis/viperbar"
    case sponsors = "https://github.com/sponsors/kaonis"
    case coffee = "https://ko-fi.com/harrykaonis"
    case issues = "https://github.com/kaonis/viperbar/issues"
    case privacy = "https://github.com/kaonis/viperbar/blob/main/docs/code-signing.md#privacy-policy"
}
