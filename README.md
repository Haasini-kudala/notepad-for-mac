# Notepad for Mac

<img src="Resources/Notepad.png" alt="Notepad for Mac logo" width="160">

I missed Windows Notepad after switching to a Mac, so I built the notepad I wanted.

Notepad for Mac is a native macOS app for quick notes and plain-text files. Write in a simple editor, open a tab when you need another note, and turn on writing tools in Settings when you want them.

**[Download Notepad 1.7.2 preview for Mac (.dmg)](https://github.com/kudala-bharani/notepad-for-mac/releases/download/v1.7.2-preview/Notepad-1.7.2.dmg)**

macOS 13 Ventura or later · Apple silicon and Intel · [Installation instructions](#install)

This started as something I built for myself. I’m sharing it for anyone who wants the same experience, and anyone who wants to help improve it. Bug reports, feature ideas, and pull requests are welcome.

## Settings and writing

Notepad starts with plain text and the system appearance. Choose **Notepad → Settings…** or press **⌘,** to open the Settings tab. Choose a category to find its controls. Press **⌘W** while viewing Settings to return to your note.

- **Markdown formatting** enables live Markdown, the corresponding Format commands, and Paste as Markdown.
- **Checkboxes** enables interactive task lists independently of Markdown. **Move completed checkboxes to the bottom** groups finished tasks below unfinished tasks when you toggle a checkbox.
- **Drag to reorder checklist items** adds a handle beside each checklist item in **Settings → Editing**. It starts off and requires Checkboxes. Dragging an item moves its nested children and can be undone in one step.
- **Kanban board** in **Settings → Editing → Organization** adds **View → Kanban Board**. Add plain-text cards to To Do, Doing, or Done, and use each card’s menu to edit or move it. The board is off by default. Cards and their order stay saved when you turn it off.
- **Wrap long lines** fits long lines to the editor width.
- **Check spelling as you type** shows the system spelling indicators for misspelled words. Automatic correction stays off, so the text you type is left as entered.
- **Restore tabs and drafts on launch** opens previous tabs automatically. **File → Restore Saved Tabs** brings drafts back whenever automatic restore is off.
- **Always show the tab bar** keeps the bar visible when you have one tab. The bar appears automatically when you open more tabs.
- **Show tabs in a sidebar** lists tabs on the left. Turn it on in **Notepad → Settings… → Tabs & Drafts**. Notepad remembers your layout and keeps your open notes in order when you switch.
- **Drag to reorder tabs** lets you drag note tabs by their titles. Find it in **Notepad → Settings… → Tabs & Drafts**. It is off by default, and Notepad remembers the order with your drafts.
- **Appearance** offers System, Light, Dark, and Paper themes, with font and text-size controls.
- **Custom Theme** in **Settings → Appearance** lets you set editor background and text colors and choose matte transparency. It starts off. Notepad remembers your choices and uses a contrasting text color when the selected colors are too similar.

File opening and saving, Find, and separate undo history for each tab are available in the plain editor. Drafts and their saved formatting remain available when optional tools are off.

The app is written in Objective-C using AppKit and Foundation. Notes are stored on your Mac, and the source builds with Apple’s tools.

## Updates

Choose **Notepad → Check for Updates…** to look for a new version. With **Automatically check for updates** enabled in Settings, Notepad checks when it opens and periodically while it runs. If a background check finds a new version, a download button appears in the title bar. The update dialog shows the version’s release notes when available.

If your copy of Notepad predates the update menu, install the newer app from a disk image once.

## Install

Notepad runs on macOS 13 Ventura or later. The public disk image is signed with Developer ID and notarized by Apple. It includes one app for both Apple silicon and Intel Macs.

### Install from a disk image

1. Use the download link above, or open the [1.7.2 preview release](https://github.com/kudala-bharani/notepad-for-mac/releases/tag/v1.7.2-preview) and click **Notepad-1.7.2.dmg** under **Assets**.
2. Double-click the `.dmg` in Finder. Drag **Notepad** onto the **Applications** shortcut in the window.
3. Eject the disk image in Finder, then open **Notepad** from Applications. You can delete the downloaded disk image after that.

**Updating a previous installation?** Quit Notepad with **⌘Q** first. Drag the app from the disk image into the folder that contains your existing copy and choose **Replace**. The source installer uses your home Applications folder. To open it in Finder, press **⇧⌘G**, enter `~/Applications`, and press Return. Your tabs and drafts are stored separately. Bring them back with **File → Restore Saved Tabs**, or turn on automatic restore in Settings.

### Install from the source ZIP

1. On the repository’s main page, click the green **Code** button and choose **Download ZIP**.
2. In Finder, open **Downloads** and double-click the ZIP to extract it. If your browser already extracted it, open the folder. Keep the files together until installation finishes.
3. If Notepad is running, quit it with **⌘Q**. In the extracted folder, double-click **Install Notepad.command**.
4. A Terminal window opens and runs the installer. It builds Notepad on your Mac, installs it at `~/Applications/Notepad.app`, and launches it. After that you can open Notepad from Spotlight.

If Terminal asks for Apple’s Command Line Tools, run `xcode-select --install` in Terminal, finish Apple’s installation, then double-click **Install Notepad.command** again. The source installer builds and signs its copy locally. If Finder blocks the command file, dismiss the alert, open **System Settings → Privacy & Security**, and choose **Open Anyway** for **Install Notepad.command** under **Security**. [More installation details](INSTALL.txt)

## Writing and formatting

With **Markdown formatting** on, Notepad formats Markdown as you type. The **Format** menu also lets you apply paragraph and inline styles to existing text. The checkbox shortcut works when **Checkboxes** is on.

| Type or press | Result |
| --- | --- |
| `#` then Space at the start of a line | Heading 1. Use up to six hashes for other heading levels. |
| A new heading marker at the start of an existing heading | Changes that line’s heading level. |
| Return at the end of a heading | Starts regular text on the next line. |
| Return at the start of a heading with text | Inserts a regular line above it and preserves the heading below. |
| `**bold**` | Bold text. You can also type two stars, put the caret between them, and start writing. |
| `_italic_` or `__italic__` | Italic text while typing. You can also write between two prewritten underscores. |
| `~~text~~` | Strikethrough. |
| `>` then Space at the start of a line | Quote. |
| `-` then Space, or `1.` then Space | Bulleted or numbered list. |
| Tab at the start of a list item | Indents the item into a sublist. Shift-Tab moves it back a level. |
| `[]` or `[ ]` at the start of a line | Checkbox. Click it or use **Format → Toggle Checkbox** to change its state. |
| `[text](https://example.com)` | Link. |
| A word between single backticks | Inline code. |
| Three backticks on a line, then Return | Code block. Type three backticks on their own line and press Return to finish. |

Return continues an enabled list at its current level. On an empty nested item, Return moves back a level. On an empty top-level item, Return ends the list. With completed-item sorting on, changing a checkbox's state may move it within its uninterrupted task list, keeping any nested children with it.

When writing between prewritten emphasis markers, press Right Arrow or Escape to finish that typing style. Live typing accepts `__italic__` as a convenience. Opening a Markdown file follows the usual convention that double underscores mean bold.

**Edit → Paste as Markdown** formats supported Markdown from your clipboard. Ordinary paste keeps the clipboard text. To make pasted HTTP and HTTPS addresses clickable, turn on **Make pasted URLs clickable** in **Notepad → Settings… → Editing**. The option is off by default and works independently of Markdown. Links are kept with saved drafts, and saving as `.txt` writes the visible text.

Markdown files opened with formatting off start as source text. Saving as `.md` preserves supported formatting as Markdown.

## Shortcuts and appearance

| Shortcut | Action |
| --- | --- |
| ⌘T | New tab |
| ⌘W | Close tab |
| ⇧⌘T | Reopen a recently closed tab |
| ⌘O | Open a file |
| ⌘S | Save the current tab as a file |
| ⇧⌘S | Save As |
| ⌘F | Find in the current tab |
| ⌘Z / ⇧⌘Z | Undo / redo |
| ⌥⇧⌘V | Paste as Markdown |
| ⌘+ or ⌘= / ⌘− / ⌘0 | Increase / decrease / reset text size |

Choose the theme, font, and text size in **Notepad → Settings… → Appearance**. The Font menu starts with System (the default) and Monospaced, followed by the font families installed on your Mac. Your choice applies to open and new notes and is remembered the next time you open Notepad. If the font is unavailable, Notepad uses System. Code stays monospaced.

## Drafts and files

Open tabs and their formatting are saved in `~/Library/Application Support/com.kudala.notepad/session.json`. This draft data is separate from the installed app, so updating the app preserves it. Use **File → Restore Saved Tabs** for drafts from previous launches, or **⇧⌘T** to reopen a recently closed tab.

Use **⌘S** when you want a file outside the app. Edits to an opened file remain in the draft session until you explicitly save the file. Theme, font, and text-size preferences use macOS user defaults.

You can remove the downloaded ZIP and source folder after installation. Move any notes you saved inside that folder before deleting it.

## Build and contribute

To build without installing, run this from the repository folder on your Mac.

```bash
./scripts/build.sh
```

Run the native checks with this command.

```bash
./scripts/test.sh
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, project structure, and what to include in a bug report or pull request. Small fixes, editing improvements, and accessibility work are welcome. For larger features, open an issue first so we can discuss how they fit the simple scratchpad workflow.

This is an early community release. Native editing behavior and draft recovery are the most important areas to test across macOS versions.

## License

[MIT](LICENSE). Created by Kudala Bharani Kumar Reddy.
