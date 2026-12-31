' Starts the widget with no console window, so there is no terminal to close by accident.
folder = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File """ & folder & "\ClaudeWidget.ps1""", 0, False
