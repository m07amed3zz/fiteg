# Signing key

`debug.keystore` — RSA 2048, alias `androiddebugkey`, validity 10000 days,
DN `CN=Android Debug,O=Android,C=US`, cert SHA-256
`43fcff01747df30d82dd8369e32004fe64de3c486ec1a33e167ead0f540c670c`.

The store/key password is in the vault, not in this repo. Restore it to
`~/.android/debug.keystore` before building so new APKs install over the old one.
