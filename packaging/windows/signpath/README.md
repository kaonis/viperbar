# Windows signing preparation

These are proposed [SignPath artifact configurations](https://docs.signpath.io/artifact-configuration/reference). No subscription, GitHub App access or signing credential is implied. Packaging and pull request verification remain unsigned. See the [code signing policy](../../../docs/code-signing.md).

## Before activation

1. Obtain Foundation approval, confirm the required MFA and roles, and have SignPath validate the two XML configurations. Restrict signing to this repository, the reviewed Windows release workflow and approved release refs. Require manual approval for each request.
2. Follow the [GitHub Actions integration](https://docs.signpath.io/trusted-build-systems/github). Use GitHub-hosted runners, pin actions to full commits and limit any signing credentials to the protected release job. Never expose them to pull request code.
3. For each native CPU, check out the release commit and build the staged payload as in `scripts/package-windows.ps1`. Set the required `version` parameter to the exact product version from the reviewed tag without its leading v. It must match the CLI. Keep x64 and ARM64 artifacts separate.

## Two signing requests per architecture

- **programs.xml** expects a GitHub Actions artifact with just `ViperBar.exe` and `viper-battery.exe` at its root. Submit the artifact ID, then verify both signed outputs, the expected publisher and the timestamp before replacing the two unsigned files in the staged payload. Do not rebuild after this step.
- Create the portable ZIP and run `scripts/build-installer.ps1` from that same payload. For **setup.xml**, stage a copy of the NSIS installer as `ViperBar-Setup.exe` alone at the artifact root. The final installer must be signed separately because it wraps the payload. Rename the signed result for distribution without changing its bytes.

Do not submit third-party DLLs, complete release ZIPs, arbitrary binaries or the NSIS-generated uninstaller to these configurations. Only the two programs and outer installer are covered.

Verify all three final signatures and timestamps with the Windows SDK's `signtool verify /pa /all /tw`. Treat warnings as failures. Check the expected signer and product metadata. Recompute the ZIP and installer checksums, test clean installation and removal on both CPUs and verify that the installed payload matches the portable files. Publish a new version with its corresponding source and signing status.

## Local checks

`scripts/verify-windows.ps1` invokes `scripts/test-signing-inputs.ps1` for the packaged outputs on fresh runners. It compares the allowed file names, product and file versions, and XML rules. This offline check cannot validate server policy or prove a file has been signed.
