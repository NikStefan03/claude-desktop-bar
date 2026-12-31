# Desktop bar for Claude Code

A small message bar for the Windows desktop. Type a message, press Enter, and the reply appears next to the bar. It can sit on the desktop or line up with the taskbar.

This is an unofficial community project. It is not made or endorsed by Anthropic.

![The message bar](images/bar.png)

## Screenshots

These use a sample conversation.

**Chatting:** replies appear next to the bar, and follow-up questions continue the same chat.

![A short chat about why cats purr](images/chat.png)

**Asking first:** before a change or command, Claude shows what it wants to do and waits for you.

![Claude asking to run a command that creates a folder, with Deny and Allow buttons](images/approval.png)

## Requirements

- Windows 10 or 11
- [Claude Code](https://code.claude.com/docs) installed and logged in with your own account

The bar has no login of its own. It runs the Claude Code on your PC, so messages count toward your own usage.

## Install

1. Download this repository and unzip it to a folder you want to keep.
2. Double-click `Launch.vbs`.

To have it open when you log in, right-click the orange star and tick **Start with Windows**. If you move the folder later, untick it and tick it again.

## Use

- **Enter** sends, **Shift+Enter** adds a line.
- Click the star to show or hide the chat.
- Right-click the star for model, effort, access, size, position and startup options.
- To move the bar, tick **Draggable** and drag the star. Drop it on the taskbar to line it up there.

## What it can do on your PC

In its default mode, the bar can do what Claude Code can do in a terminal: read and change files, run commands, and use the apps you have connected. Change this under **Access**:

| Setting | Behavior |
| --- | --- |
| Full, ask first (default) | Shows each change or command with Allow and Deny. Some read-only actions run without asking. |
| Full, auto mode | Uses Claude Code's auto mode, which decides what is safe and rarely asks. |
| Chat and web only | Can only chat and search the web. |

Approved commands really run. Read them before you click Allow.

## Privacy

Messages, and anything Claude reads to answer them, are sent to Anthropic through Claude Code. Claude Code also saves conversations on your PC. The bar itself stores only its position and preferences, in `settings.json`.

## Uninstall

Untick **Start with Windows**, choose **Close**, then delete the folder.

## License

[MIT](LICENSE)
