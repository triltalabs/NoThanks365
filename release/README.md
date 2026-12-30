# Verified releases

The public command pins the exact UTF-8 bytes of `release/win.ps1` (LF, no BOM). Publish the identical file as `dist/win` on trilta.com. When changing it, update the pin in both READMEs and the site in the same rollout. Old pins fail closed. Keep this loader stable across ordinary releases.

The release key signs the ASCII first line of NoThanks365.txt without its newline using RSA-3072 PKCS#1 v1.5 and SHA-256. Line two is the Base64 signature. Only the public CSP blob belongs here. The private key is DPAPI-protected for the signing user in `%LOCALAPPDATA%\Trilta\Signing\NoThanks365.dpapi`. Never publish it. A copy of this file alone cannot restore the signing identity on a new PC. Arrange protected recovery of the signing profile before migration. Loss or compromise requires a new key and new command pins. Use `-Initialize` only when provisioning a new identity in an empty signing location with no public.txt. Never overwrite an existing identity.

1. Review and test the exact clean main commit. From the repository root in Windows PowerShell, choose an unused version and empty output folder outside the repo.
2. Run `./release/Publish-Package.ps1 -Version v0.1.0 -OutputDirectory $out`. This packages HEAD without uploading anything. Run `./release/Test-Release.ps1 -Directory $out` in Windows PowerShell 5.1 and PowerShell 7. It invokes only the launcher's diagnostic mode.
3. Tag that commit and publish both NoThanks365.zip and NoThanks365.txt together as assets of the corresponding latest GitHub release. Never reuse a tag. Do not select a prerelease as latest.
4. Verify the served command with `-CheckOnly` after its final scriptblock invocation, inside the outer braces. Check that the release ZIP matches the local artifact. Use a disposable VM for real changes.

The user trusts the original command and their PowerShell environment. GitHub selects the latest release. Signature checks alone cannot detect replay of an older valid release. No persistent updater runs. Keep the download on the official GitHub release page available for offline use.
