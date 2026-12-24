<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/icon-dark.png">
    <img src="Docs/icon-light.png" width="128" alt="Font-o-mat app icon">
  </picture>
</p>

<h1 align="center">Font-o-mat</h1>

<p align="center">Your own fonts, installed on your iPhone and iPad.</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/screenshot-dark.png">
    <img src="Docs/screenshot-light.png" width="380" alt="Font-o-mat on iPhone Duo">
  </picture>
</p>

Bundles your fonts into an app and installs them system-wide, one by one or all at once, so other apps can use
them. No configuration profiles, no data leaves the device. English and German. iPhone and iPad, iOS 26 or later.

## Add your fonts

The repository contains no fonts. Bring your own and build the app yourself:

1. Copy your `.otf` and `.ttf` files into `FontOMat/Fonts/`. Subfolders are fine.
2. Open `Font-o-mat.xcodeproj` in Xcode 27.1 or later. Under **Signing & Capabilities**, choose your team and a
   bundle identifier of your own.
3. Run the scheme `Font-o-mat` on your device and tap **Install All**.

There is no list to maintain: every build copies whatever is in the folder into the app, which reads it at launch.
To add or remove fonts later, change the folder and build again. Git ignores its contents, so your fonts stay private.
Check that their licenses allow this use.

## Development

```sh
xcodebuild test -project Font-o-mat.xcodeproj -scheme Font-o-mat \
  -destination 'platform=iOS Simulator,name=iPhone Duo'
```

- **Tests** also pass without fonts. With fonts, they report files that cannot be read.
- **Version:** set `MARKETING_VERSION` only in `Config/Version.xcconfig`. The build number (`yyyyMMdd.HHmmss`)
  is written before every build by a pre-action of the scheme (`Scripts/bump_build_number.sh`); set
  `KEEP_BUILD_NUMBER = YES` in `Config/BuildNumber.xcconfig` to keep it once. New schemes need the same pre-action.
- **Translations** are in `FontOMat/Localizable.xcstrings`.

## License

[MIT](LICENSE). It covers the app, not the fonts you add.
