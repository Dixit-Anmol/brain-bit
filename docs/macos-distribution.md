# macOS Distribution

Unsigned or ad-hoc signed macOS builds are blocked by Gatekeeper on other Macs,
even when downloaded from a private GitHub Release. For normal distribution,
builds must be signed with an Apple Developer ID Application certificate,
notarized by Apple, and stapled.

## GitHub Secrets

Add these secrets to the private repository before running the
`macOS signed release` workflow:

- `MACOS_CERTIFICATE_BASE64`: Base64-encoded `.p12` export of the Developer ID
  Application certificate and private key.
- `MACOS_CERTIFICATE_PASSWORD`: Password used when exporting the `.p12`.
- `MACOS_KEYCHAIN_PASSWORD`: Any strong temporary keychain password used by CI.
- `APPLE_ID`: Apple ID email for notarization.
- `APPLE_APP_SPECIFIC_PASSWORD`: App-specific password for that Apple ID.
- `APPLE_TEAM_ID`: Apple Developer Team ID.

## Export Certificate

Export the Developer ID Application certificate from Keychain Access as a `.p12`,
then base64 encode it:

```sh
base64 -i DeveloperIDApplication.p12 | pbcopy
```

Paste the copied value into `MACOS_CERTIFICATE_BASE64`.

## Run Release

Open GitHub Actions, run `macOS signed release`, and provide a new tag such as
`v1.0.1`. The workflow builds the app, signs it with hardened runtime, creates a
DMG, submits the DMG for notarization, staples it, and uploads it to a GitHub
Release.
