Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Global state
$script:isDark = $false
if (-not $script:pinnedItems) { $script:pinnedItems = @() }

function Set-Theme {
    param(
        [System.Windows.Forms.Form]$form,
        [System.Windows.Forms.ListBox]$listBox,
        [System.Windows.Forms.Button[]]$buttons,
        [System.Windows.Forms.TextBox]$searchBox
    )
    if ($script:isDark) {
        $form.BackColor = '#2e2e2e'
        $form.ForeColor = 'White'
        $listBox.BackColor = '#3e3e3e'
        $listBox.ForeColor = 'White'
        $searchBox.BackColor = '#3e3e3e'
        $searchBox.ForeColor = 'White'
        foreach ($b in $buttons) {
            $b.BackColor = '#4e4e4e'
            $b.ForeColor = 'White'
        }
    } else {
        $form.BackColor = 'White'
        $form.ForeColor = 'Black'
        $listBox.BackColor = 'White'
        $listBox.ForeColor = 'Black'
        $searchBox.BackColor = 'White'
        $searchBox.ForeColor = 'Black'
        foreach ($b in $buttons) {
            $b.BackColor = 'White'
            $b.ForeColor = 'Black'
        }
    }
}

function Show-ChoiceForm {
    param (
        [string]$Title = "Select a script to run",
        [string[]]$Options,
        [switch]$ShowManageButton
    )

    $form = New-Object System.Windows.Forms.Form
    $form.Text = $Title
    $form.Width = 420
    $form.Height = 420
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.Topmost = $true

    $searchBox = New-Object System.Windows.Forms.TextBox
    $searchBox.Width = 320
    $searchBox.Location = New-Object System.Drawing.Point(20, 10)
    $searchBox.Font = New-Object System.Drawing.Font("Segoe UI", 10)
    $form.Controls.Add($searchBox)

    $listBox = New-Object System.Windows.Forms.ListBox
    $listBox.Width = 370
    $listBox.Height = 260
    $listBox.Location = New-Object System.Drawing.Point(20, 40)
    $listBox.Font = New-Object System.Drawing.Font("Segoe UI", 10)

    function Refresh-ListBox {
        $listBox.Items.Clear()
        $query = $searchBox.Text.Trim().ToLower()
        $filteredOptions = if ([string]::IsNullOrWhiteSpace($query)) {
            $Options
        } else {
            $Options | Where-Object { $_.ToLower().Contains($query) }
        }
        $pinned = $script:pinnedItems | Where-Object { $_ -in $filteredOptions }
        $unpinned = $filteredOptions | Where-Object { $_ -notin $pinned }

        if ($pinned.Count -gt 0) {
            $listBox.Items.Add("📌 --- Pinned ---")
            $pinnedDisplay = $pinned | ForEach-Object { "✔️ $_" }
            $listBox.Items.AddRange($pinnedDisplay)
            $listBox.Items.Add("──────────────")
        }
        $listBox.Items.AddRange($unpinned)
    }

    $searchBox.Add_TextChanged({ Refresh-ListBox })
    Refresh-ListBox
    $form.Controls.Add($listBox)

    $okButton = New-Object System.Windows.Forms.Button
    $okButton.Text = "Run Script"
    $okButton.Size = New-Object System.Drawing.Size(90, 30)
    $okButton.Location = New-Object System.Drawing.Point(20, 310)
    $okButton.Add_Click({
        $item = $listBox.SelectedItem
        if ($item -and $item -notmatch "^────────|^📌|^---") {
            $form.Tag = $item -replace "^✔️ ", ""
            $form.Close()
        }
    })

    $manageButton = New-Object System.Windows.Forms.Button
    $manageButton.Text = "Manage Scripts"
    $manageButton.Size = New-Object System.Drawing.Size(120, 30)
    $manageButton.Location = New-Object System.Drawing.Point(125, 310)
    $manageButton.Add_Click({ $form.Tag = "__MANAGE__"; $form.Close() })

    $exitButton = New-Object System.Windows.Forms.Button
    $exitButton.Text = "Exit"
    $exitButton.Size = New-Object System.Drawing.Size(90, 30)
    $exitButton.Location = New-Object System.Drawing.Point(260, 310)
    $exitButton.Add_Click({ $form.Tag = "Exit"; $form.Close() })

    $moonButton = New-Object System.Windows.Forms.Button
    $moonButton.Text = "🌙"
    $moonButton.FlatStyle = "Flat"
    $moonButton.FlatAppearance.BorderSize = 0
    $moonButton.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 10)
    $moonButton.Size = New-Object System.Drawing.Size(30, 30)
    $moonButton.Location = New-Object System.Drawing.Point(345, 5)
    $moonButton.Add_Click({ $script:isDark = -not $script:isDark; $form.Tag = "__RELOAD__"; $form.Close() })

    $form.Controls.AddRange(@($okButton, $manageButton, $exitButton, $moonButton))
    Set-Theme -form $form -listBox $listBox -buttons @($okButton, $manageButton, $exitButton) -searchBox $searchBox

    $listBox.Add_MouseDown({
        param($sender, $args)
        if ($args.Button -eq 'Right') {
            $index = $listBox.IndexFromPoint($args.X, $args.Y)
            if ($index -ge 0) {
                $item = $listBox.Items[$index]
                if ($item -notmatch "^────────|^📌|^---") {
                    $actualItem = $item -replace "^✔️ ", ""
                    if ($actualItem -in $script:pinnedItems) {
                        $script:pinnedItems = $script:pinnedItems | Where-Object { $_ -ne $actualItem }
                    } else {
                        $script:pinnedItems += $actualItem
                    }
                    Refresh-ListBox
                }
            }
        }
    })

    $listBox.Add_DoubleClick({
        $item = $listBox.SelectedItem
        if ($item -and $item -notmatch "^────────|^📌|^---") {
            $form.Tag = $item -replace "^✔️ ", ""
            $form.Close()
        }
    })

    [void]$form.ShowDialog()
    return $form.Tag
}

function Add-CustomScript {
    param ([string]$targetFolder)
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Filter = "PowerShell Scripts (*.ps1)|*.ps1"
    $dialog.Title = "Select script to add"
    if ($dialog.ShowDialog() -eq 'OK') {
        $dest = Join-Path $targetFolder ([System.IO.Path]::GetFileName($dialog.FileName))
        Copy-Item $dialog.FileName $dest -Force
        [System.Windows.Forms.MessageBox]::Show("Script added!", "Success", 0, 64)
    }
}

function Remove-CustomScript {
    param ([string]$targetFolder)
    $files = Get-ChildItem -Path $targetFolder -Filter *.ps1 -File -ErrorAction SilentlyContinue
    if ($files.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show("No scripts to remove.", "Info", 0, 64); return
    }
    $choices = $files | ForEach-Object { $_.Name }
    $choice = Show-ChoiceForm -Title "Remove Script" -Options $choices
    if ($choice -and $choice -ne "Exit") {
        Remove-Item -Path (Join-Path $targetFolder $choice) -Force
        [System.Windows.Forms.MessageBox]::Show("Removed: $choice", "Done", 0, 64)
    }
}

function Show-ManageScriptsMenu {
    param ([string]$targetFolder)
    $choice = Show-ChoiceForm -Title "Manage Scripts" -Options @("➕ Add Script", "🗑️ Remove Script", "Back")
    switch ($choice) {
        "➕ Add Script"    { Add-CustomScript -targetFolder $targetFolder }
        "🗑️ Remove Script" { Remove-CustomScript -targetFolder $targetFolder }
    }
}

# === Toolbox Start ===
$scriptFolder = "C:\Users\Naor\Desktop\Naor Scripts"
$customFolder = Join-Path $scriptFolder "CustomScripts"
if (-not (Test-Path $customFolder)) {
    New-Item -Path $customFolder -ItemType Directory | Out-Null
}

do {
    $coreMenu = @(
        "📁 NTFS Permissions Tool",
        "👥 Group Membership Tool",
        "📧 Display Name Resolver",
        "📊 Group Members to Excel Export"
    )

    $customMenu = @()
    $ps1Files = Get-ChildItem -Path $customFolder -Filter *.ps1 -File -ErrorAction SilentlyContinue
    foreach ($file in $ps1Files) {
        $customMenu += "🧩 $($file.BaseName)"
    }

    $menuOptions = $coreMenu
    if ($customMenu.Count -gt 0) {
        $menuOptions += "──────────────"
        $menuOptions += $customMenu
    }
    $menuOptions += "❌ Exit"

    $choice = Show-ChoiceForm -Title "🛠️ PowerShell ScriptsHub" -Options $menuOptions -ShowManageButton

    if ($choice -eq "Exit") { break }
    if ($choice -eq "__RELOAD__") { continue }
    if ($choice -eq "__MANAGE__") {
        Show-ManageScriptsMenu -targetFolder $customFolder
        continue
    }

    switch ($choice) {
        { $_ -like "*NTFS*" } { & "$scriptFolder\AddFoldersPermissions.ps1" }
        { $_ -like "*Group Membership*" } { & "$scriptFolder\AddGroupsPermissions.ps1" }
        { $_ -like "*Display*" } { & "$scriptFolder\NamesToUsers.ps1" }
        { $_ -like "*Excel*" } { & "$scriptFolder\PrintGroupMembers.ps1" }
        { $_ -like "🧩 *" } {
            $scriptName = $choice -replace "^🧩 ", ""
            $scriptPath = Join-Path $customFolder "$scriptName.ps1"
            if (Test-Path $scriptPath) {
                & $scriptPath
            } else {
                [System.Windows.Forms.MessageBox]::Show("Script not found: $scriptPath", "Error", 0, 16)
            }
        }
    }

} while ($true)

Write-Host "🛑 ScriptsHub closed."
