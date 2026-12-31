# Code signing policy

**Windows v1.1.0-beta.1 is unsigned.** ViperBar is seeking support from the [SignPath Foundation](https://signpath.org/). Signing is not active. The published beta and ordinary Actions previews have no ViperBar Authenticode signature.

For future Windows releases approved and signed through the Foundation, the attribution will be “Free code signing provided by [SignPath.io](https://signpath.io/), certificate by [SignPath Foundation](https://signpath.org/)”. The Foundation will appear as the publisher. A future signature does not apply to earlier downloads.

Check the release notes for each version, then compare the downloaded file with its SHA256SUMS entry. This detects a file mismatch. It does not identify a publisher. For signed builds, also check **Properties → Digital Signatures** for a valid publisher and timestamp.

## Responsibilities

ViperBar is maintained independently. The following roles are assigned to the same maintainer.

| Role | Maintainer | Responsibility |
| --- | --- | --- |
| Author and committer | [@kaonis](https://github.com/kaonis) | Maintain source, dependencies, packaging and workflows. |
| Reviewer | [@kaonis](https://github.com/kaonis) | Review external contributions, including changes to scripts and CI, before merging. |
| Signing approver | [@kaonis](https://github.com/kaonis) | Check the revision, build origin, test results and files before manually approving each signing request. |

All participants with these roles must use MFA on GitHub and SignPath before signing is enabled. No signing credentials belong in the repository or in pull request builds.

## Release scope

Only ViperBar-owned executables built from the [public repository](https://github.com/kaonis/viperbar) on GitHub-hosted runners are candidates for signing. The Windows application, CLI and per-user Setup must share a product name and version. Bundled third-party files keep their own licenses and any existing signatures. Never submit them to be signed as ViperBar.

Signed releases must pass the [Windows package checks](windows.md#test-matrix) and signature verification on both supported architectures. Publish checksums computed after signing and matching source. Report suspected problems with a link to the release, file name and SHA-256 through [GitHub issues](https://github.com/kaonis/viperbar/issues). Omit personal data and device identifiers.

## Privacy policy

ViperBar reads battery and charging status locally. It does not collect usage analytics, record input or send device identifiers or readings to a server. Settings and alert preferences stay on your computer. An optional sign-in entry starts the app locally.

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.

Choosing a project or support link opens your browser. Those sites apply their own privacy policies, including [GitHub](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) and [Ko-fi](https://ko-fi.com/privacy). Donations are optional and unlock no features.
