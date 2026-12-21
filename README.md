# Moonletters

A macOS menu bar app for typing emoji by shortcode in any app. Type the trigger (`:::` by default) and a list of emoji appears by the caret, Slack style. Keep typing to narrow it down.

| Key | Action |
|---|---|
| Up / Down | Move the selection |
| Return or Tab | Replace what you typed with the selected emoji |
| Esc | Close the list and leave your text alone |

Typing a space or punctuation, clicking, using a Cmd or Ctrl shortcut, or switching apps also closes the list.

Right after the trigger, before any letters, Return and Tab only insert an emoji if you've moved the selection with the arrows, so a line that ends in `:::`, like a Markdown fence, still works.

The list matches shortcodes, keywords and words in each emoji's full name, so `:::face` finds 😀 "grinning face".

Can't remember the shortcode at all? Choose **Search Emoji…** from the menu bar icon. Search by any words, like `cat heart`, or leave the search empty to browse everything. Return or a double-click types the emoji into the app you were using, and Esc closes the window.

## Build

Requires macOS 14 or later and Xcode.

```sh
make test      # unit tests
make run       # build build/Moonletters.app and launch it
make install   # copy it to /Applications and launch it
```

The app is signed with the ByWater Developer ID by default, so the Accessibility grant survives rebuilds. Pass `SIGN_IDENTITY=-` to sign ad hoc instead, which means granting Accessibility again after every build.

Build from a normal terminal such as Ghostty. A shell started from a browser (TermTabs) quarantines every file it writes, and macOS then refuses to run the freshly built binaries.

## Release

`make notarize` builds the app, sends it to Apple for notarization, staples the ticket, and leaves `build/Moonletters-<version>.zip` ready to share. The version comes from `CFBundleShortVersionString` in `Info.plist`.

It needs notarization credentials in your keychain, stored once:

```sh
xcrun notarytool store-credentials bywater-notary --apple-id <apple id> --team-id 46LCYCHVHM
```

It prompts for an app-specific password (create one at account.apple.com under Sign-In and Security). Pass `NOTARY_PROFILE=<name>` to use a different stored profile.

## Permissions

On first launch, macOS asks for Accessibility permission (System Settings > Privacy & Security > Accessibility). Moonletters needs it to see what you type and to read the caret position. It starts working as soon as the permission is granted, no relaunch needed.

Password fields hide keystrokes from all apps, so the list never appears there.

Firefox and Chrome only report their text fields and caret over Accessibility once an assistive app asks them to, so Moonletters asks whenever one comes to the front, the way VoiceOver does. That uses a little more memory in the browser until it restarts. Apps that never report the caret's position on screen, like Ghostty and Terminal, get the list by the mouse pointer instead.

## Changing the trigger

Choose **Change Trigger…** from the menu bar icon. The new trigger works right away. **Use Default** returns to `:::`.

It's stored in the `trigger` setting, so this works too, followed by quitting Moonletters from its menu bar icon and opening it again:

```sh
defaults write com.bywatersolutions.Moonletters trigger ';;'
```

## Emoji data

Shortcodes and tags come from [gemoji](https://github.com/github/gemoji) (`Resources/emoji.json`, MIT license in `Resources/GEMOJI_LICENSE`).

## License

Licensed under the GPLv3, see `LICENSE`.
