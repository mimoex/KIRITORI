# KIRITORI

**English** | [日本語](README_JA.md)

**[SETUNA2](https://github.com/hpywin/SETUNA2) inspired screenshot pinning utility for macOS.**

KIRITORI is a lightweight native macOS utility for capturing part of the screen and keeping the captured image floating above other windows.

Instead of capturing a screenshot, saving it to a file, and opening it in another application, KIRITORI lets you simply select an area and leave it on the desktop as a floating reference image.

![example\_1](Screenshots/example1.jpg)

## Features

* Capture a rectangular region of the screen
* Pin captured images above other windows
* Move pinned screenshots by dragging them
* Keep screenshots visible when another application becomes active
* Display multiple screenshots at the same time
* Copy a selected screenshot to the clipboard with `⌘C`
* Close a selected screenshot with `Esc`
* Right-click menu for:

  * Copy
  * Save as PNG
  * Close
* Multi-display support
* Supports displays positioned to the left, right, or above the main display
* Works with different display resolutions and scaling factors
* Automatically excludes KIRITORI's own pinned screenshots from new captures
* Menu bar application with no Dock icon

## Usage

Start a capture with:

```text
Control + Shift + Z
```

Then drag the mouse to select the area you want to capture.

### Pinned screenshot controls

| Action            | Operation   |
| ----------------- | ----------- |
| Capture           | `⌃⇧Z`       |
| Select screenshot | Left click  |
| Move screenshot   | Left drag   |
| Copy screenshot   | `⌘C`        |
| Close screenshot  | `Esc`       |
| Context menu      | Right click |

Multiple screenshots can be pinned at the same time.

## Requirements

* macOS 14 or later
* Swift toolchain / Xcode Command Line Tools
* Screen Recording permission

KIRITORI uses native macOS frameworks and does not require Electron or another bundled browser runtime.

## Build

Clone the repository and build the application:

```bash
git clone https://github.com/mimoex/KIRITORI.git
cd KIRITORI
make
```

The application bundle will be generated at:

```text
dist/KIRITORI.app
```

Run it with:

```bash
open dist/KIRITORI.app
```

For a clean rebuild:

```bash
make clean
make
```

## Screen Recording Permission

KIRITORI requires macOS Screen Recording permission.

On first use, macOS should request permission. If necessary, open:

**System Settings → Privacy & Security → Screen & System Audio Recording**

and enable KIRITORI.

You may need to restart the application after granting permission.


## Why KIRITORI?

The name is derived from the Japanese word **[切り取り](https://translate.google.com/?sl=ja&tl=en&text=%E5%88%87%E3%82%8A%E5%8F%96%E3%82%8A&op=translate)** (*kiritori*), which means "cutting out" or "cropping."

The name reflects KIRITORI's core function: cutting out a region of the screen and keeping it as a floating screenshot.

The workflow is inspired by [SETUNA2](https://github.com/hpywin/SETUNA2): capture something on screen and immediately leave the result floating above your workspace.

This is particularly useful when referencing:

* Numbers or values from another window
* Configuration screens
* Documentation
* Tables
* Error messages
* Small sections of diagrams
* UI elements while developing software

The goal is to keep the application small and focused rather than turn it into a full screenshot editor.

## Status

KIRITORI is currently under development.

The core screenshot-pinning workflow is functional, including repeated captures and multi-display operation.

Possible future improvements include:

* Opacity control
* Re-capturing the previous region
* Optional mouse passthrough
* Keyboard shortcut customization
* Improved visual indication of the selected screenshot
* Persistent pinned screenshots

## Acknowledgements

KIRITORI is inspired by the workflow and concept of SETUNA2.

KIRITORI is an independent project and is not affiliated with the original Setuna project or its developers.
