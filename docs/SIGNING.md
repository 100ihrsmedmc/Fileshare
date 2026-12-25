# Signing the Android build

`flutter build apk --release` works without any setup: it falls back to the
debug key, which is fine for installing the APK on your own phones.

For a build you can update later (or upload to a store), use your own key.

## 1. Create a keystore (once)

```bash
keytool -genkeypair -v \
  -keystore ~/fileshare-release.jks \
  -alias fileshare \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Fileshare, O=Fileshare, C=IQ"
```

Keep `fileshare-release.jks` and its passwords safe: losing them means you can
never update the app under the same signature.

## 2. Point Gradle at it

Create `android/key.properties` (already git-ignored):

```properties
storeFile=/absolute/path/to/fileshare-release.jks
storePassword=…
keyAlias=fileshare
keyPassword=…
```

`android/app/build.gradle.kts` picks the file up automatically and signs the
release build with it. Without the file, the debug key is used.

## 3. Let GitHub Actions sign the release

Add four repository secrets (`Settings → Secrets and variables → Actions`):

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 fileshare-release.jks` |
| `ANDROID_STORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | `fileshare` |
| `ANDROID_KEY_PASSWORD` | key password |

The `release` workflow writes them into `android/key.properties` before
building when they exist, so the published APK carries your key.
