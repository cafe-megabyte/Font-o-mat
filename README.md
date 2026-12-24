# Font-o-mat

Native SwiftUI font-provider app for iOS 26 and later. It discovers all `.otf` and `.ttf` files in the bundled `Fonts` folder at runtime and installs or removes them through Core Text.

## Run on a device

1. Open `Font-o-mat.xcodeproj` in Xcode 27.1 or later.
2. Select the **Font-o-mat** target, choose your development team, and use a unique bundle identifier.
3. In **Signing & Capabilities**, verify that **Fonts → Install Fonts** is enabled.
4. Run on an iPhone or iPad. Persistent font installation requires the system permission dialog and is best verified on a physical device.

The project uses a blue Xcode folder reference for `FontOMat/Fonts`. Files added there are copied recursively into the next app build without changes to Swift code or to a static font list.

## Verification

```sh
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer \
  xcodebuild test \
  -project Font-o-mat.xcodeproj \
  -scheme Font-o-mat \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

`CTFontManagerIsSupportedFont` is not available on iOS in Apple's current SDK. The repository therefore validates candidates by their extension and by successfully creating Core Text descriptors from the actual file data.
