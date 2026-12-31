# Desktop message bar for Claude. Uses the Claude Code login on this PC (no API key).
# By default it can do what Claude Code does in a terminal and asks before acting. Right-click the
# star > Access to switch to chat only, or to auto mode.
# Enter sends, Shift+Enter adds a line. Click the orange star to show or hide the chat; right-click it for options.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing

$mutex = New-Object System.Threading.Mutex($false, 'Local\ClaudeWidget')
try { $owned = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $owned = $true }
if (-not $owned) { exit }

$settingsPath = Join-Path $PSScriptRoot 'settings.json'
$startupLink = Join-Path ([Environment]::GetFolderPath('Startup')) 'Claude Widget.lnk'
$plainText = 'Be concise and direct. Write plain text only: no Markdown, headings, tables or asterisks.'
$chatPrompt = "You are Claude, answering in a small desktop chat widget. $plainText Use web search when current information is needed."
$agentPrompt = "The user is talking to you through a small desktop chat widget on their Windows PC, not a terminal. $plainText " +
    'They may ask everyday questions as well as tasks on this PC. If you need to ask something, ask it in your reply.'
# --- Window ---
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Claude Widget" Width="480" Height="500" WindowStyle="None" ResizeMode="NoResize"
        AllowsTransparency="True" Background="Transparent" ShowInTaskbar="False"
        FontFamily="Bahnschrift, Segoe UI">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Height" Value="28"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bg" CornerRadius="14" Background="Transparent" Padding="8,0">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="#30FFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="6"/>
      <Setter Property="MinWidth" Value="6"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb">
                      <Border CornerRadius="3" Background="#70FFFFFF"/>
                    </ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <StackPanel x:Name="Root" VerticalAlignment="Top">
    <Border CornerRadius="21" Background="#99101014" BorderBrush="#60FFFFFF" BorderThickness="1" MinHeight="42">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="42"/>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="42"/>
        </Grid.ColumnDefinitions>
        <Border x:Name="Handle" Background="#01000000" Cursor="Hand">
          <TextBlock Text="&#x273B;" FontFamily="Segoe UI Symbol" FontSize="19" Foreground="#E07B53"
                     HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <TextBlock x:Name="Placeholder" Grid.Column="1" Text="Message Claude" Foreground="#B0FFFFFF" FontSize="15"
                   Margin="3,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
        <TextBox x:Name="Prompt" Grid.Column="1" Background="Transparent" Foreground="White" CaretBrush="White" BorderThickness="0"
                 FontSize="15" AcceptsReturn="True" TextWrapping="Wrap" MaxLines="5" VerticalScrollBarVisibility="Auto"
                 VerticalContentAlignment="Center" Margin="0,9"/>
        <Button x:Name="Send" Grid.Column="2" Width="32" Height="32" Content="&#xE724;" FontSize="14"
                FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" ToolTip="Send"/>
      </Grid>
    </Border>
    <Border x:Name="Panel" CornerRadius="16" Background="#D0101014" BorderBrush="#40FFFFFF" BorderThickness="1"
            Margin="0,8,0,0" Padding="14,12,8,6" Visibility="Collapsed">
      <StackPanel>
        <RichTextBox x:Name="Chat" Background="Transparent" Foreground="White" BorderThickness="0" IsReadOnly="True"
                     IsUndoEnabled="False" IsDocumentEnabled="True" MaxHeight="300" VerticalScrollBarVisibility="Auto"/>
        <Border x:Name="Approval" CornerRadius="10" Background="#28E07B53" BorderBrush="#A0E07B53" BorderThickness="1"
                Margin="0,8,6,0" Padding="10,8,6,6" Visibility="Collapsed">
          <StackPanel>
            <TextBlock x:Name="ApprovalTitle" Foreground="White" FontSize="14" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,0,0,4"/>
            <TextBox x:Name="ApprovalText" Background="Transparent" Foreground="White" BorderThickness="0" FontSize="12" FontFamily="Consolas"
                     IsReadOnly="True" TextWrapping="Wrap" MaxHeight="96" VerticalScrollBarVisibility="Auto"/>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,4,0,0">
              <Button x:Name="Deny" Content="Deny" MinWidth="64"/>
              <Button x:Name="Allow" Content="Allow" MinWidth="64" FontWeight="SemiBold" Foreground="#FFB391"/>
            </StackPanel>
          </StackPanel>
        </Border>
        <DockPanel Margin="0,6,0,0" LastChildFill="True">
          <Button x:Name="Hide" DockPanel.Dock="Right" Content="Hide"/>
          <Button x:Name="NewChat" DockPanel.Dock="Right" Content="New chat"/>
          <Button x:Name="Copy" DockPanel.Dock="Right" Content="Copy reply"/>
          <TextBlock x:Name="Status" Foreground="#B0FFFFFF" FontSize="12" Margin="2,0,0,0" VerticalAlignment="Center"/>
        </DockPanel>
      </StackPanel>
    </Border>
  </StackPanel>
</Window>
'@
$window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
foreach ($name in 'Root', 'Handle', 'Placeholder', 'Prompt', 'Send', 'Panel', 'Chat', 'Hide', 'NewChat', 'Copy', 'Status', 'Approval', 'ApprovalTitle', 'ApprovalText', 'Allow', 'Deny') {
    $ui[$name] = $window.FindName($name)
}

# --- Staying in front of the taskbar ---
Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class TaskbarDock {
    [StructLayout(LayoutKind.Sequential)] struct Point { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct Rect { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct MonitorInfo { public int Size; public Rect Monitor, Work; public uint Flags; }
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(Point p);
    [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint flags);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out Rect r);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(Point p, uint flags);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr m, ref MonitorInfo info);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int index);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int ht, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    const uint KeepPlace = 0x13; // no size, no move, no activate
    static string ClassOf(IntPtr h) { StringBuilder s = new StringBuilder(128); GetClassName(h, s, 128); return s.ToString(); }
    static bool IsTaskbar(string c) { return c == "Shell_TrayWnd" || c == "Shell_SecondaryTrayWnd"; }

    // x, y: a point on the bar, in screen pixels.
    public static string Keep(IntPtr self, int x, int y) {
        Point p; p.X = x; p.Y = y;
        bool topmost = (GetWindowLong(self, -20) & 8) != 0;
        IntPtr front = GetForegroundWindow();
        if (front != IntPtr.Zero && front != self) {
            string c = ClassOf(front);
            MonitorInfo m = new MonitorInfo(); m.Size = Marshal.SizeOf(m);
            Rect r;
            if (c != "Progman" && c != "WorkerW" && !IsTaskbar(c) && GetWindowRect(front, out r) &&
                GetMonitorInfo(MonitorFromPoint(p, 2), ref m) &&
                r.Left <= m.Monitor.Left && r.Top <= m.Monitor.Top && r.Right >= m.Monitor.Right && r.Bottom >= m.Monitor.Bottom) {
                if (topmost) {
                    SetWindowPos(self, new IntPtr(-2), 0, 0, 0, 0, KeepPlace);
                    SetWindowPos(self, front, 0, 0, 0, 0, KeepPlace);
                }
                return "fullscreen";
            }
        }
        if (!topmost || IsTaskbar(ClassOf(GetAncestor(WindowFromPoint(p), 2)))) {
            SetWindowPos(self, new IntPtr(-1), 0, 0, 0, 0, KeepPlace);
            return "raised";
        }
        return "ok";
    }
}
"@

# --- Size and position ---
# The window has a fixed height and its empty part is click-through, so the bar never
# jumps while a reply grows. barTop is the top of the bar itself.
$baseWidth = $window.Width
$baseHeight = $window.Height
$script:barTop = 0.0
$script:docked = $false       # sitting on the taskbar
$script:alwaysOnTop = $false
function Set-Size([double]$scale) {
    $script:scale = $scale
    $ui.Root.LayoutTransform = New-Object System.Windows.Media.ScaleTransform $scale, $scale
    $window.Width = $baseWidth * $scale
    $window.Height = $baseHeight * $scale
}
function Get-Monitor {
    $pixels = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Width / [System.Windows.SystemParameters]::PrimaryScreenWidth
    $bar = New-Object System.Drawing.Rectangle ([int]($window.Left * $pixels)), ([int]($script:barTop * $pixels)), ([int]($window.Width * $pixels)), ([int](42 * $script:scale * $pixels))
    $screen = [System.Windows.Forms.Screen]::FromRectangle($bar)
    @{ Top = $screen.WorkingArea.Top / $pixels; WorkBottom = $screen.WorkingArea.Bottom / $pixels; Bottom = $screen.Bounds.Bottom / $pixels }
}
function Update-Placement {
    $monitor = Get-Monitor
    $barHeight = 42 * $script:scale
    $overlap = $script:barTop + $barHeight - $monitor.WorkBottom
    $strip = $monitor.Bottom - $monitor.WorkBottom
    $script:docked = $strip -gt 8 -and $overlap -gt $barHeight / 3
    if ($script:docked) {
        # Dropped on the taskbar: line up with its middle.
        $script:barTop = [math]::Min($monitor.WorkBottom + ($strip - $barHeight) / 2, $monitor.Bottom - $barHeight)
    } else {
        $script:barTop = [math]::Max($monitor.Top, [math]::Min($script:barTop, $monitor.WorkBottom - $barHeight))
    }

    # Open replies above the bar when there is not enough room below it.
    $below = $monitor.WorkBottom - $script:barTop
    $above = $script:barTop + $barHeight - $monitor.Top
    $openUp = $script:docked -or ($below -lt $window.Height -and $above -gt $below)
    $ui.Root.Children.Remove($ui.Panel)
    if ($openUp) {
        $ui.Root.Children.Insert(0, $ui.Panel)
        $ui.Panel.Margin = '0,0,0,8'
        $ui.Root.VerticalAlignment = 'Bottom'
        $window.Top = $script:barTop + $barHeight - $window.Height
    } else {
        $null = $ui.Root.Children.Add($ui.Panel)
        $ui.Panel.Margin = '0,8,0,0'
        $ui.Root.VerticalAlignment = 'Top'
        $window.Top = $script:barTop
    }
    $window.Topmost = $script:docked -or $script:alwaysOnTop
}
function Set-Position([double]$left, [double]$top) {
    $screen = [System.Windows.SystemParameters]
    $maxLeft = $screen::VirtualScreenLeft + $screen::VirtualScreenWidth - $window.Width
    $window.Left = [math]::Max($screen::VirtualScreenLeft, [math]::Min($left, $maxLeft))
    $script:barTop = $top
    Update-Placement
}
function Update-Dock {
    if (-not $script:docked) { return }
    $handle = (New-Object System.Windows.Interop.WindowInteropHelper $window).Handle
    $point = $ui.Handle.PointToScreen((New-Object System.Windows.Point ($ui.Handle.ActualWidth / 2), ($ui.Handle.ActualHeight / 2)))
    [TaskbarDock]::Keep($handle, [int]$point.X, [int]$point.Y)
}
# --- Settings ---
$script:draggable = $false
$script:access = 'ask'   # ask, auto or chat
$script:model = ''       # empty: Claude Code's own default
$script:effort = ''      # empty: Claude Code's own default
$script:restart = $false # start Claude again before the next message, to use a new model or effort
Set-Size 1.2
$area = [System.Windows.SystemParameters]::WorkArea
Set-Position ($area.Left + ($area.Width - $window.Width) / 2) ($area.Bottom - 110)
if (Test-Path $settingsPath) {
    try {
        $saved = Get-Content $settingsPath -Raw -Encoding utf8 | ConvertFrom-Json
        if ($saved.Scale) { Set-Size $saved.Scale }
        $script:alwaysOnTop = [bool]$saved.Topmost
        if ($saved.Access -in 'ask', 'auto', 'chat') { $script:access = $saved.Access }
        if ($saved.Model -in 'fable', 'opus', 'sonnet', 'haiku') { $script:model = $saved.Model }
        if ($saved.Effort -in 'low', 'medium', 'high', 'xhigh', 'max') { $script:effort = $saved.Effort }
        Set-Position $saved.Left $saved.Top
        $script:draggable = [bool]$saved.Draggable
    } catch { }
}
function Save-Settings {
    try {
        @{ Left = $window.Left; Top = $script:barTop; Scale = $script:scale; Topmost = $script:alwaysOnTop; Draggable = $script:draggable; Access = $script:access; Model = $script:model; Effort = $script:effort } |
            ConvertTo-Json | Set-Content $settingsPath -Encoding utf8
    } catch { }
}

# --- Talking to Claude ---
# One Claude Code process stays open per chat and exchanges one JSON message per line.
# It asks before acting through "can_use_tool" requests, shown here with Allow and Deny.
$utf8 = New-Object System.Text.UTF8Encoding $false
$script:claude = $null     # the running process and its pending reads
$script:run = $null        # the reply in progress
$script:sessionId = $null  # lets a restarted process continue the same chat
$script:lastReply = ''
$script:approvals = New-Object System.Collections.ArrayList
$script:idleSince = Get-Date

function Find-Claude {
    $command = Get-Command claude.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }
    $local = Join-Path $env:USERPROFILE '.local\bin\claude.exe'
    if (Test-Path $local) { return $local }
    throw 'Claude Code was not found. Install it and log in first.'
}

function Start-Claude {
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = Find-Claude
    $start.Arguments = '-p --input-format stream-json --output-format stream-json --include-partial-messages --verbose '
    if ($script:model) { $start.Arguments += "--model $script:model " }
    if ($script:effort) { $start.Arguments += "--effort $script:effort " }
    $script:restart = $false
    if ($script:access -eq 'chat') {
        $start.Arguments += '--safe-mode --strict-mcp-config --disable-slash-commands --tools WebSearch --allowedTools WebSearch ' +
            '--system-prompt "' + $chatPrompt + '"'
    } else {
        # The same tools, settings and connected apps as the terminal. The tools left out need
        # a terminal menu; without them Claude simply asks in its reply.
        $start.Arguments += '--permission-prompt-tool stdio --disallowedTools AskUserQuestion EnterPlanMode ExitPlanMode ' +
            '--permission-mode ' + $(if ($script:access -eq 'auto') { 'auto' } else { 'manual' }) +
            ' --append-system-prompt "' + $agentPrompt + '"'
    }
    if ($script:sessionId) { $start.Arguments += " --resume $script:sessionId" }
    $start.WorkingDirectory = $env:USERPROFILE
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $start.RedirectStandardOutput = $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $start.StandardErrorEncoding = $utf8
    $process = [System.Diagnostics.Process]::Start($start)
    $script:claude = @{
        Process = $process; Line = $process.StandardOutput.ReadLineAsync(); Errors = $process.StandardError.ReadToEndAsync()
    }
}

function Stop-Claude {
    if (-not $script:claude) { return }
    $process = $script:claude.Process
    $script:claude = $null
    $timer.Stop()
    # Closing its input lets Claude finish cleanly; otherwise end it and anything it started.
    try { $process.StandardInput.Close() } catch { }
    if (-not $process.WaitForExit(1500)) { & "$env:SystemRoot\System32\taskkill.exe" /PID $process.Id /T /F | Out-Null }
    $process.Dispose()
}

function Send-Json($message) {
    $bytes = $utf8.GetBytes(($message | ConvertTo-Json -Compress -Depth 50) + "`n")
    $stream = $script:claude.Process.StandardInput.BaseStream
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Flush()
}

# --- Showing the chat ---
# Each entry is one block: "you" (a bubble), "claude" (the answer), "step" (an action or progress
# note) or "note" (a message from the widget itself).
$script:parts = New-Object System.Collections.ArrayList
function Clear-Chat {
    $script:parts.Clear()
    $ui.Chat.Document = New-Object System.Windows.Documents.FlowDocument -Property @{ PagePadding = '0'; FontFamily = $window.FontFamily }
}
Clear-Chat

function Set-PartStyle($part, [string]$kind) {
    $part.Kind = $kind
    $size, $color, $margin = $(switch ($kind) {
        'claude' { 14, '#FFFFFF', '0,0,6,4' }
        'step' { 12, '#90FFFFFF', '0,2,6,2' }
        'note' { 12, '#FFB391', '0,4,6,4' }
    })
    $part.Block.FontSize = $size
    $part.Block.LineHeight = $size * 1.4
    $part.Block.Foreground = $color
    $part.Block.Margin = $margin
}

function Add-Part([string]$kind, [string]$text) {
    if ($kind -eq 'you') {
        # A read-only text box, so the message can be selected and copied.
        $label = New-Object System.Windows.Controls.TextBox -Property @{
            Text = $text; TextWrapping = 'Wrap'; FontSize = 13; Foreground = 'White'; IsReadOnly = $true; Cursor = 'IBeam'
            Background = 'Transparent'; BorderThickness = '0'; Padding = '0'; SelectionBrush = '#F0905F'
        }
        $copyItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Copy'; Tag = $label }
        $copyItem.Add_Click({
            $copied = $(if ($this.Tag.SelectedText) { $this.Tag.SelectedText } else { $this.Tag.Text })
            try { [System.Windows.Clipboard]::SetText($copied); $ui.Status.Text = 'Copied' } catch { $ui.Status.Text = 'Could not copy' }
        })
        $label.ContextMenu = New-Object System.Windows.Controls.ContextMenu
        $null = $label.ContextMenu.Items.Add($copyItem)
        # Let the mouse wheel scroll the chat when the pointer is over a bubble.
        $label.Add_PreviewMouseWheel({ $_.Handled = $true; $ui.Chat.ScrollToVerticalOffset($ui.Chat.VerticalOffset - $_.Delta * 0.4) })
        $bubble = New-Object System.Windows.Controls.Border -Property @{
            Child = $label; CornerRadius = '12'; Background = '#38FFFFFF'; Padding = '9,6,9,7'; HorizontalAlignment = 'Right'; MaxWidth = 340
        }
        $top = $(if ($script:parts.Count) { 16 } else { 0 })
        $part = @{ Kind = $kind; Block = New-Object System.Windows.Documents.BlockUIContainer $bubble }
        $part.Block.Margin = "0,$top,6,8"
    } else {
        $run = New-Object System.Windows.Documents.Run $text
        $part = @{ Block = New-Object System.Windows.Documents.Paragraph $run; Run = $run }
        Set-PartStyle $part $kind
    }
    $ui.Chat.Document.Blocks.Add($part.Block)
    $null = $script:parts.Add($part)
    $part
}

# Start the answer: an orange label, then the text itself.
function Start-Answer {
    $star = New-Object System.Windows.Documents.Run ([string][char]0x273B + ' ') -Property @{ FontFamily = 'Segoe UI Symbol' }
    $label = New-Object System.Windows.Documents.Paragraph $star
    $label.Inlines.Add('Claude')
    $label.FontSize = 12; $label.FontWeight = 'SemiBold'; $label.Foreground = '#F0905F'; $label.Margin = '0,8,0,3'
    $ui.Chat.Document.Blocks.Add($label)
    $script:run.Answer = Add-Part 'claude' ''
    $script:run.Answer.Label = $label
}

# Show waiting text a few whole words at a time, so it flows instead of arriving in lumps.
function Show-Pending([switch]$All) {
    $text = $script:run.Pending
    if (-not $script:run.Answer) { $text = $text.TrimStart() }
    if (-not $text) { return }
    $take = $text.Length
    if (-not $All) {
        $from = [math]::Min([math]::Max(4, [int]($text.Length / 8)), $text.Length - 1)
        $end = $text.IndexOfAny([char[]]" `n", $from)
        if ($end -ge 0) { $take = $end + 1 } elseif ($text.Length -lt 60 -and -not $script:run.Done) { return }
    }
    if (-not $script:run.Answer) { Start-Answer }
    $script:run.Answer.Run.Text += $text.Substring(0, $take)
    $script:run.Pending = $text.Substring($take)
}

# Text written before an action was a progress note, so dim it: only the final answer stays bright.
function Add-Step([string]$text) {
    Show-Pending -All
    if ($script:run.Answer) {
        $null = $ui.Chat.Document.Blocks.Remove($script:run.Answer.Label)
        $script:run.Answer.Run.Text = $script:run.Answer.Run.Text.Trim()
        Set-PartStyle $script:run.Answer 'step'
        $script:run.Answer = $null
    }
    $null = Add-Part 'step' $text
}

# Keep the start of the answer in view, with the question above it when both fit.
function Show-Chat {
    if (-not $script:run -or $script:run.Scrolled) { return }
    $ui.Chat.UpdateLayout()
    if (-not $script:run.Answer) { $ui.Chat.ScrollToEnd(); return }
    $forward = [System.Windows.Documents.LogicalDirection]::Forward
    $top = $script:run.Answer.Label.ContentStart.GetCharacterRect($forward).Top
    if ($script:run.Question) {
        $question = $script:run.Question.Block.Child.TranslatePoint((New-Object System.Windows.Point 0, 0), $ui.Chat).Y
        if ($top - $question -lt 150) { $top = $question }
    }
    if ([double]::IsInfinity($top) -or [double]::IsNaN($top)) { return }
    $ui.Chat.ScrollToVerticalOffset([math]::Max(0, $ui.Chat.VerticalOffset + $top - 2))
}

function Start-Run($question) {
    $script:run = @{ Question = $question; Answer = $null; Pending = ''; Scrolled = $false; StopAt = $null; Done = $false }
    $ui.Status.Text = 'Thinking...'
    $ui.Send.Content = [string][char]0xE71A
    $ui.Send.ToolTip = 'Stop'
    $timer.Interval = [TimeSpan]::FromMilliseconds(33)
    $timer.Start()
}

function Complete-Run([string]$status) {
    Show-Pending -All
    $script:approvals.Clear()
    Show-Approval
    Show-Chat
    $script:run = $null
    $script:idleSince = Get-Date
    $ui.Status.Text = $status
    $ui.Send.Content = [string][char]0xE724
    $ui.Send.ToolTip = 'Send'
    $timer.Interval = [TimeSpan]::FromMilliseconds(500)
}
# --- Approvals ---
function Get-Action([string]$tool, $details) {
    switch -Regex ($tool) {
        '^(Bash|PowerShell)$' { return @{ Title = 'run a command'; Text = $details.command; Note = $details.description } }
        '^Write$' { return @{ Title = 'create or replace a file'; Text = "$($details.file_path)`n`n$($details.content)" } }
        '^Edit$' { return @{ Title = 'edit a file'; Text = "$($details.file_path)`n`nReplace:`n$($details.old_string)`n`nWith:`n$($details.new_string)" } }
        '^Read$' { return @{ Title = 'read a file'; Text = $details.file_path } }
        '^WebFetch$' { return @{ Title = 'open a web page'; Text = $details.url } }
        default { return @{ Title = "use $tool"; Text = ($details | ConvertTo-Json -Depth 20) } }
    }
}

function Show-Approval {
    if ($script:approvals.Count -eq 0) {
        $ui.Approval.Visibility = 'Collapsed'
        $ui.Chat.MaxHeight = 300
        return
    }
    $request = $script:approvals[0].request
    $action = Get-Action $request.tool_name $request.input
    $ui.ApprovalTitle.Text = "Claude wants to $($action.Title)"
    $ui.ApprovalText.Text = $(if ($action.Note) { "$($action.Text)`n`n($($action.Note))" } else { $action.Text })
    $ui.ApprovalText.ScrollToHome()
    $ui.Chat.MaxHeight = 120
    $ui.Approval.Visibility = 'Visible'
    $ui.Panel.Visibility = 'Visible'
    $ui.Status.Text = 'Waiting for you'
    $ui.Chat.ScrollToEnd()
}

function Send-Decision([bool]$allow) {
    if ($script:approvals.Count -eq 0) { return }
    $request = $script:approvals[0]
    $script:approvals.RemoveAt(0)
    $decision = $(if ($allow) { @{ behavior = 'allow' } } else { @{ behavior = 'deny'; message = 'The user denied this action. Do not try to do it another way; ask what they want instead.' } })
    Send-Json @{ type = 'control_response'; response = @{ subtype = 'success'; request_id = $request.request_id; response = $decision } }
    if (-not $allow -and $script:run) { Add-Step 'You denied that.'; Show-Chat }
    $ui.Status.Text = 'Working...'
    Show-Approval
}

# --- Reading replies ---
function Read-Event([string]$line) {
    # Tool output can be huge and is not shown, so do not parse it.
    if (-not $line.StartsWith('{') -or $line.StartsWith('{"type":"user"')) { return }
    $message = $line | ConvertFrom-Json
    if ($message.type -eq 'control_request') {
        if ($message.request.subtype -eq 'can_use_tool') {
            if (-not $script:run) { Start-Run }
            $null = $script:approvals.Add($message)
            Show-Approval
        } else {
            Send-Json @{ type = 'control_response'; response = @{ subtype = 'error'; request_id = $message.request_id; error = 'Not supported by this widget' } }
        }
        return
    }
    if ($message.type -eq 'control_cancel_request') {
        foreach ($old in @($script:approvals | Where-Object { $_.request_id -eq $message.request_id })) { $script:approvals.Remove($old) }
        Show-Approval
        return
    }
    if ($message.parent_tool_use_id) { return }   # a helper agent's own output
    if ($message.type -eq 'stream_event') {
        $part = $message.event
        if ($part.type -eq 'message_start' -and -not $script:run) {
            # Claude picked up again by itself, for example when a background task finished.
            Start-Run
        }
        if (-not $script:run) { return }
        if ($part.type -eq 'content_block_start' -and $part.content_block.type -eq 'text') {
            if ($script:run.Answer -or $script:run.Pending) { $script:run.Pending = $script:run.Pending.TrimEnd() + "`n`n" }
            $ui.Status.Text = 'Writing...'
        }
        elseif ($part.type -eq 'content_block_delta' -and $part.delta.type -eq 'text_delta') { $script:run.Pending += $part.delta.text }
    } elseif ($message.type -eq 'assistant' -and $script:run) {
        # List every action, including ones that did not need approval.
        foreach ($block in @($message.message.content | Where-Object { $_.type -eq 'tool_use' })) {
            $action = Get-Action $block.name $block.input
            $summary = ("$($action.Text)" -replace '\s+', ' ').Trim()
            if ($summary.Length -gt 90) { $summary = $summary.Substring(0, 90) + '...' }
            Add-Step "$($block.name): $summary"
            if ($script:approvals.Count -eq 0) { $ui.Status.Text = 'Working...' }
        }
    } elseif ($message.type -eq 'result') {
        if ($message.session_id) { $script:sessionId = $message.session_id }
        if (-not $script:run) { return }
        if ($script:run.StopAt) { Complete-Run 'Stopped' }
        elseif ($message.is_error) {
            $reason = $(if ($message.result) { $message.result } else { "$($message.errors)" })
            Show-Pending -All
            if ($reason -and -not ($script:run.Answer -and $script:run.Answer.Run.Text.EndsWith($reason))) { $null = Add-Part 'note' $reason }
            Complete-Run 'Something went wrong'
        } else {
            $script:lastReply = $message.result
            if (-not $script:run.Answer -and -not $script:run.Pending) { $script:run.Pending = "$($message.result)" }
            $script:run.Done = $true   # finishes once the waiting text has been shown
        }
    }
}

function Update-Claude {
    $changed = $false
    $budget = [System.Diagnostics.Stopwatch]::StartNew()
    while ($script:claude -and $script:claude.Line.IsCompleted -and $budget.ElapsedMilliseconds -lt 40) {
        $line = $script:claude.Line.Result
        if ($null -eq $line) {
            $reason = $(if ($script:claude.Errors.Wait(500)) { $script:claude.Errors.Result.Trim() })
            Stop-Claude
            if ($script:run) {
                if ($script:run.StopAt) { Complete-Run 'Stopped' }
                else {
                    Show-Pending -All
                    $null = Add-Part 'note' $(if ($reason) { $reason } else { 'Claude closed before finishing.' })
                    Complete-Run 'Something went wrong'
                }
            }
            return
        }
        $script:claude.Line = $script:claude.Process.StandardOutput.ReadLineAsync()
        try { Read-Event $line } catch { $ui.Status.Text = "$($_.Exception.Message)" }
        $changed = $true
    }
    if ($script:run -and ($changed -or $script:run.Pending -or $script:run.Done)) {
        Show-Pending
        Show-Chat
        if ($script:run.Done -and -not $script:run.Pending.Trim()) { Complete-Run '' }
    }
    if ($script:run -and $script:run.StopAt -and (Get-Date) -gt $script:run.StopAt) {
        Stop-Claude
        Complete-Run 'Stopped'
    }
    # Free the memory after a while; the next message picks the chat up again.
    if (-not $script:run -and $script:claude -and ((Get-Date) - $script:idleSince).TotalMinutes -gt 15) { Stop-Claude }
}

function Stop-Message {
    if (-not $script:run -or $script:run.StopAt) { return }
    if ($script:run.Done) { Complete-Run ''; return }
    $script:run.StopAt = (Get-Date).AddSeconds(4)   # force it after this
    $script:approvals.Clear()
    Show-Approval
    $ui.Status.Text = 'Stopping...'
    try { Send-Json @{ type = 'control_request'; request_id = [guid]::NewGuid().ToString(); request = @{ subtype = 'interrupt' } } } catch { }
}

function Send-Prompt {
    if ($script:run) { return }
    $text = $ui.Prompt.Text.Trim()
    if (-not $text) { return }
    try {
        if ($script:claude -and ($script:restart -or $script:claude.Process.HasExited)) { Stop-Claude }
        if (-not $script:claude) { Start-Claude }
        Send-Json @{ type = 'user'; message = @{ role = 'user'; content = $text } }
        Start-Run (Add-Part 'you' $text)
        $ui.Panel.Visibility = 'Visible'
        Show-Chat
        $ui.Prompt.Clear()
    } catch {
        Stop-Claude
        $ui.Panel.Visibility = 'Visible'
        $ui.Status.Text = "$($_.Exception.Message)"
    }
}

function Set-Access([string]$mode) {
    if ($script:run) { Stop-Claude; Complete-Run 'Stopped' } else { Stop-Claude }
    $script:access = $mode   # used when the next message starts Claude again
}

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(60)
$timer.Add_Tick({ try { Update-Claude } catch { $ui.Status.Text = "$($_.Exception.Message)" } })

# --- Controls ---
$ui.Prompt.Add_TextChanged({ $ui.Placeholder.Visibility = $(if ($ui.Prompt.Text) { 'Hidden' } else { 'Visible' }) })
$ui.Prompt.Add_PreviewKeyDown({
    $shift = [System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Shift
    if ($_.Key -eq 'Return' -and -not $shift) { $_.Handled = $true; Send-Prompt }
})
$ui.Send.Add_Click({ if ($script:run) { Stop-Message } else { Send-Prompt } })
$ui.Copy.Add_Click({
    if ($script:lastReply) {
        try { [System.Windows.Clipboard]::SetText($script:lastReply); $ui.Status.Text = 'Copied' } catch { $ui.Status.Text = 'Could not copy' }
    }
})
$ui.NewChat.Add_Click({
    if ($script:run) { Stop-Claude; Complete-Run '' } else { Stop-Claude }
    $script:sessionId = $null
    $script:lastReply = ''
    Clear-Chat
    $ui.Panel.Visibility = 'Collapsed'
    $null = $ui.Prompt.Focus()
})
$ui.Allow.Add_Click({ try { Send-Decision $true } catch { $ui.Status.Text = "$($_.Exception.Message)" } })
$ui.Deny.Add_Click({ try { Send-Decision $false } catch { $ui.Status.Text = "$($_.Exception.Message)" } })
$ui.Prompt.Add_GotKeyboardFocus({ if ($script:run) { $ui.Panel.Visibility = 'Visible' } })
# Once you scroll, stop moving the view until the next message.
$ui.Chat.Add_PreviewMouseWheel({ if ($script:run) { $script:run.Scrolled = $true } })
$ui.Chat.AddHandler([System.Windows.Controls.Primitives.Thumb]::DragStartedEvent, [System.Windows.Controls.Primitives.DragStartedEventHandler]{ if ($script:run) { $script:run.Scrolled = $true } })
$ui.Hide.Add_Click({ $ui.Panel.Visibility = 'Collapsed' })
function Switch-Chat {
    if ($ui.Panel.Visibility -eq 'Visible') { $ui.Panel.Visibility = 'Collapsed'; return }
    if ($script:parts.Count) { $ui.Panel.Visibility = 'Visible' }
    $null = $window.Activate()
    $null = $ui.Prompt.Focus()
}
function Update-Handle {
    $ui.Handle.Cursor = $(if ($script:draggable) { [System.Windows.Input.Cursors]::SizeAll } else { [System.Windows.Input.Cursors]::Hand })
    $ui.Handle.ToolTip = $(if ($script:draggable) { 'Drag to move, click to show or hide the chat' } else { 'Click to show or hide the chat, right-click for options' })
}
$ui.Handle.Add_MouseLeftButtonDown({
    $left = $window.Left; $top = $window.Top
    if ($script:draggable) { try { $window.DragMove() } catch { } }
    if ($window.Left -eq $left -and $window.Top -eq $top) { Switch-Chat; return }   # a click, not a drag
    $script:barTop += $window.Top - $top
    Update-Placement
    Save-Settings
})
Update-Handle
# --- Menu ---
$menu = New-Object System.Windows.Controls.ContextMenu
$showItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Show chat' }
$showItem.Add_Click({ if ($script:parts.Count) { $ui.Panel.Visibility = 'Visible' } })
$accessItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Access' }
foreach ($option in @('Full, ask first', 'ask'), @('Full, auto mode', 'auto'), @('Chat and web only', 'chat')) {
    $choice = New-Object System.Windows.Controls.MenuItem -Property @{ Header = $option[0]; Tag = $option[1]; IsChecked = ($option[1] -eq $script:access) }
    $choice.Add_Click({
        Set-Access $this.Tag
        foreach ($other in $accessItem.Items) { $other.IsChecked = $other.Tag -eq $script:access }
        Save-Settings
    })
    $null = $accessItem.Items.Add($choice)
}
$modelItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Model' }
foreach ($option in @('Default', ''), @('Fable', 'fable'), @('Opus', 'opus'), @('Sonnet', 'sonnet'), @('Haiku', 'haiku')) {
    $choice = New-Object System.Windows.Controls.MenuItem -Property @{ Header = $option[0]; Tag = $option[1]; IsChecked = ($option[1] -eq $script:model) }
    $choice.Add_Click({
        $script:model = $this.Tag
        $script:restart = $true
        foreach ($other in $modelItem.Items) { $other.IsChecked = $other.Tag -eq $script:model }
        Save-Settings
    })
    $null = $modelItem.Items.Add($choice)
}
$effortItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Effort' }
foreach ($option in @('Default', ''), @('Low', 'low'), @('Medium', 'medium'), @('High', 'high'), @('Extra high', 'xhigh'), @('Max', 'max')) {
    $choice = New-Object System.Windows.Controls.MenuItem -Property @{ Header = $option[0]; Tag = $option[1]; IsChecked = ($option[1] -eq $script:effort) }
    $choice.Add_Click({
        $script:effort = $this.Tag
        $script:restart = $true
        foreach ($other in $effortItem.Items) { $other.IsChecked = $other.Tag -eq $script:effort }
        Save-Settings
    })
    $null = $effortItem.Items.Add($choice)
}
$sizeItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Size' }
foreach ($option in @('Small', 1.0), @('Medium', 1.2), @('Large', 1.5), @('Extra large', 2.0)) {
    $choice = New-Object System.Windows.Controls.MenuItem -Property @{ Header = $option[0]; Tag = $option[1]; IsChecked = ($option[1] -eq $script:scale) }
    $choice.Add_Click({
        $center = $window.Left + $window.Width / 2
        Set-Size $this.Tag
        Set-Position ($center - $window.Width / 2) $script:barTop
        foreach ($other in $sizeItem.Items) { $other.IsChecked = $other.Tag -eq $script:scale }
        Save-Settings
    })
    $null = $sizeItem.Items.Add($choice)
}
$dragItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Draggable'; IsCheckable = $true; IsChecked = $script:draggable }
$dragItem.Add_Click({ $script:draggable = $dragItem.IsChecked; Update-Handle; Save-Settings })
$topItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Always on top'; IsCheckable = $true; IsChecked = $script:alwaysOnTop }
$topItem.Add_Click({ $script:alwaysOnTop = $topItem.IsChecked; Update-Placement; Save-Settings })
$startItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Start with Windows'; IsCheckable = $true; IsChecked = (Test-Path $startupLink) }
$startItem.Add_Click({
    try {
        if ($startItem.IsChecked) { 
            $link = (New-Object -ComObject WScript.Shell).CreateShortcut($startupLink)
            $link.TargetPath = "$env:SystemRoot\System32\wscript.exe"
            $link.Arguments = '"' + (Join-Path $PSScriptRoot 'Launch.vbs') + '"'
            $link.WorkingDirectory = $PSScriptRoot
            $link.Save()
        }
        elseif (Test-Path $startupLink) { Remove-Item $startupLink }
    } catch { }
    $startItem.IsChecked = Test-Path $startupLink
})
$closeItem = New-Object System.Windows.Controls.MenuItem -Property @{ Header = 'Close' }
$closeItem.Add_Click({ $window.Close() })
foreach ($item in $showItem, $modelItem, $effortItem, $accessItem, $sizeItem, $dragItem, $topItem, $startItem, $closeItem) { $null = $menu.Items.Add($item) }
$window.ContextMenu = $menu

# --- Run ---
$dockTimer = New-Object System.Windows.Threading.DispatcherTimer
$dockTimer.Interval = [TimeSpan]::FromMilliseconds(300)
$dockTimer.Add_Tick({ try { $null = Update-Dock } catch { } })
$window.Add_ContentRendered({ $dockTimer.Start() })
$window.Add_Closing({ $dockTimer.Stop(); Stop-Claude; Save-Settings })
$null = $window.ShowDialog()
$mutex.ReleaseMutex()
