# Mac App Store build: requirements

Pluck 2.0 is listed on the Mac App Store beside its notarized disk image (tabletop-kit#26). The packaging steps are
tabletop-kit's `scripts/package-appstore.sh` (its `appstore-build` spec).

## R1 The build
- R1.1 `CHANNEL=appstore scripts/build-app.sh` (or `make appstore`) builds `build/appstore/Pluck.pkg` from the same
  sources as the disk image.
- R1.2 No build updates itself (guideline 2.4.5(vii)). The disk image's updater was removed in December 2026, as
  the App Store became the way to get Pluck (pluck#86).
- R1.3 Its entitlements leave out the Downloads folder, which nothing uses. The network client entitlement
  stays because the WKWebView preview renders nothing in the sandbox without it.
- R1.4 The build number (`BUILD_NUMBER`) is apart from the version: it is the number of commits on main
  (scripts/version.sh), so it increases with every merge and every upload. The version is the one in the
  `VERSION` file, which names the release being worked toward. The bundle declares
  `ITSAppUsesNonExemptEncryption` as false, a copyright line and the real version.

## R2 Privacy
- R2.1 A privacy manifest ships in the bundle: no tracking, no data collected, and user defaults (CA92.1).
- R2.2 `PRIVACY.md` is the privacy policy, linked from the Help menu.

## R3 Review
- R3.1 `APP-STORE-REVIEW.md` holds the review notes, with a use named for every entitlement. The file is kept out of the
  repository (`.git/info/exclude`).
