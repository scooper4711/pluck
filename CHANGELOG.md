# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Map Mode: pictures include the labels and icons the page paints over them, such as the names on a map
- About shows Pluck's version and build on the iPad and iPhone

### Changed
- The page list says that choosing pages shows only those, and the line under the images or text says when some are
  left out, such as "3 of 12 images · 4 pages chosen"
- Removed the Mac's Check for Updates command and its launch check: the App Store and TestFlight keep Pluck up to date
- The stat block names above the text look like buttons, with a copy icon: a tap copies that stat block

### Fixed
- The iPhone Duo's page list has a Done button back to the images again; on the iPhone it is at the foot of the list
- Bold and italic start and end where they do in the PDF: a comma after a spell's name is no longer italic with it
- Stat block entries with a name of several words, such as "Other Abilities" or "Critical Failure", keep all of it
- Text on pages that are stored sideways or upside down in the PDF, as in some scanned books, is no longer garbled
- Text no longer has stray characters where the page has a picture, such as before a creature's name
- A line printed on every page, such as a footer, is left out on a cover of a slightly different size than the other pages
- Labels at the side of a form that repeats on several pages, such as "Initiative" on combat sheets, no longer go missing
- A line at the foot of a page, such as a footer, no longer joins the stat block or paragraph above it
- Text comes out in the right order on many rulebook pages where traits, headings and the ends of paragraphs were mixed up
- A header or footer with a page number is left out on every page, also from page 10 on, and no longer cuts a stat
  block short
- The on-screen keyboard no longer comes up with a menu, such as More, while a PDF's images are shown
- On the iPad and iPhone, Thumbnail Size and Minimum Size stay open in the More menu while a PDF is still being read.
  They closed by themselves with every page

## [2.1.1] - 2026-12-17

### Changed
- Built on the newest shared Tableside Toolkit components

### Fixed
- HTML text is a readable size on the iPhone

[2.1.1]: https://github.com/scooper4711/pluck/releases/tag/v2.1.1

## [2.1.0] - 2026-11-21

### Added
- Close the PDF on the iPad
- Run the iPad app on the iPhone too
- Add the iPad app's window, toolbar and image grid
- Add tap selection and bookmarked recent documents

### Fixed
- Drop "unofficial" from the About tagline
- Send Scrollkeeper the download request on the iPad
- Show Paizo's notices in About Pluck

### Changed
- Copy through a Pasteboard protocol
- Update tabletop-kit to 1.11.4
- Time out CI jobs instead of waiting 6 hours
- Pin the GitHub actions to commit hashes
- Run the tests on the self-hosted Mac mini
- Require tabletop-kit 1.5.0
- Specify closing a PDF on the iPad
- Ask Scrollkeeper on the iPad to download the title
- Run the app and its UI tests on an iPhone simulator
- Specify the iPhone layout
- Require tabletop-kit 1.4.1
- Require tabletop-kit 1.4.0
- Drop the AI disclosure rule from CONTRIBUTING
- Describe the iPad app in the README
- Cover the iPad app with UI tests
- Build, install and draw an icon for the iPad app
- Add the iPad app's Xcode project
- Move the app into a PluckUI target
- Build PluckKit for the iPad as well
- Specify the iPad app
- Number every build by the commits on main
- Number every build by the commits on main
- Use tabletop-kit 1.3.0
- Specify Paizo's notices in About Pluck
- Use the shared Scrollkeeper bridge from tabletop-kit
- Specify the shared Scrollkeeper bridge

[2.1.0]: https://github.com/scooper4711/pluck/releases/tag/v2.1.0

## [2.0.0] - 2026-11-13

### Added
- Use tabletop-kit's shared empty window
- Build Pluck for the Mac App Store without its updater
- Sign Pluck into the toolkit's App Group
- Read Scrollkeeper's library from the App Group

### Fixed
- Make the updater check fail when the updater is present
- Build with no extra flags under the CI shell
- Capitalize the bundle ID like the other toolkit apps
- Keep the last letter of outlined or shadowed text

### Changed
- use the exact Community Use notice wording
- Say what deleting the app leaves on a Mac
- Say where the review notes live and drop a wrong comment
- Use tabletop-kit 0.17.0
- Use tabletop-kit 0.16.0
- Give the form field fixture a resource dictionary
- Specify reading Scrollkeeper's shared library
- Welcome signed commits without requiring them
- Add a contributing guide

[2.0.0]: https://github.com/scooper4711/pluck/releases/tag/v2.0.0

## [1.1.1] - 2026-10-20

### Added
- Preview selected images with Space
- Open titles from Scrollkeeper
- Run Pluck in the App Sandbox

### Fixed
- Bundle the universal binary from where SwiftPM built it

### Changed
- Specify Open from Scrollkeeper and Space preview
- Specify the App Sandbox
- Allow trial release builds run by hand
- Build into build/ like the other toolkit apps

[1.1.1]: https://github.com/scooper4711/pluck/releases/tag/v1.1.1

## [1.1.0] - 2026-10-15

### Added
- Show libwebp's notice in the About panel

### Fixed
- Read coverage from every test bundle

### Changed
- Say the toolkit is Mac apps, two also on the iPad
- Specify libwebp's notice in the About panel
- Rename the suite the Tableside Toolkit
- List every Society Toolkit app
- Give Pluck's stat blocks their own paragraph
- Remove the statement about the use of AI
- Open the README with the problem Pluck solves
- Call the combat tracker Turnkeeper
- Call the combat tracker Turnkeeper
- Add a screenshot with public-domain sample art
- Add the Society Toolkit section to the README

[1.1.0]: https://github.com/scooper4711/pluck/releases/tag/v1.1.0

## [1.0.0] - 2026-10-09

### Added
- Initial release

[1.0.0]: https://github.com/scooper4711/pluck/releases/tag/v1.0.0
