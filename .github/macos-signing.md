# macOS release signing

Release certificate SHA-256: `0D8C5D9E31B3581955431D8D059E8580D5F64CCA20D468EF444F50B4FB1F5321`

The release job imports this project’s dedicated self-signed certificate from
`MACOS_RELEASE_P12` (base64 PKCS#12) and `MACOS_RELEASE_PASSWORD` into a temporary
runner keychain. The fingerprint must match. Keep the original identity in the
maintainer’s login keychain. Restore that identity if either secret is lost.
Never commit private keys. Review changes to workflows and release refs before
running them with secrets.

A consistent signing identity can help macOS recognize an update. The first
transition may require renewed permissions. This certificate does not provide
Apple notarization or Developer ID trust.
