# Microsoft Store build

Build from a clean checkout of the exact revision recorded in the portable ZIP. Use PowerShell 7 on Windows with the Windows SDK packaging tools. Get the two portable archives and their SHA256SUMS files from the same successful Windows preview run on main. Check run provenance and the source archive before packaging. The MSIX contains the native tray app, command alias, runtime, license notices and source. Setup stays separate.

To test a local build after `./scripts/package-windows.ps1`, run the command below with the matching architecture. The fresh Windows CI jobs also use this test identity. Trial files stay under `.build`.

```powershell
./scripts/package-store.ps1 -Trial -Directory dist/windows-x64 -Arch x64
```

For a Store candidate, copy the three values from **Product management → Product identity** in [Partner Center](https://learn.microsoft.com/en-us/windows/apps/publish/view-app-identity-details). Use the exact publisher distinguished name including `CN=`. Select a four-part [Store version](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements) higher than any previous submission, ending in zero. The app can show a separate beta suffix.

```powershell
$store = @{
    IdentityName = Read-Host 'Package/Identity/Name'
    Publisher = Read-Host 'Package/Identity/Publisher'
    PublisherDisplayName = Read-Host 'Package/Properties/PublisherDisplayName'
    Version = Read-Host 'Store version (e.g. 1.1.0.0)'
}
foreach ($arch in 'x64','arm64') {
    ./scripts/package-store.ps1 @store -Arch $arch -Directory "dist/main/ViperBar-windows-$arch-preview"
}
```

Point the directory at the downloaded artifacts. The script checks checksums, revision and CPU, generates the icon sizes from the project artwork and runs MakeAppx. It unpacks the result and compares the identity and every payload file. Only verified packages go to `dist/store-<version>`. No signing keys are needed. Keep unsigned packages for Partner Center. Microsoft signs the packages it distributes through the Store.

## Before submitting

- Confirm both architectures, matching identities and the intended version in Partner Center. Use a single bundle or the two individual packages. Keep the consent to publish separate from uploading a draft.
- Explain `runFullTrust` for the Win32 notification area, power and device messages, local HID battery requests and console tool. The app runs as the current user without elevation, input capture, a driver or a service.
- Test on a clean Windows account with a signed test build. Exit any existing copy. Launch from Start, check the tray overflow, open Settings and About, and check that startup is initially off. Toggle it through Startup apps and test sign-in. Test the command alias in a fresh terminal. Verify uninstall removes the entry and alias.
- Follow the [hardware checklist](../../../docs/windows.md#test-matrix) and verify the [privacy policy](../../../docs/code-signing.md#privacy-policy) and support links. Packaging tests alone do not verify deployment or certification.
