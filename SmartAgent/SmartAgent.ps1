# SmartAgent.ps1 - Premium dark theme + Enter to send (plain text version - no fancy characters)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$basePath      = Split-Path -Parent $PSCommandPath
$dataPath      = Join-Path $basePath "Data"
$knowledgeFile = Join-Path $dataPath "KnowledgeBase.json"
$historyFile   = Join-Path $dataPath "ChatHistory.json"
$serverUrl     = "http://localhost:8000/chat"

$script:knowledgeBase = @()
$script:chatHistory   = @()

function Load-KnowledgeBase {
    if (Test-Path $knowledgeFile) {
        $script:knowledgeBase = Get-Content $knowledgeFile -Raw | ConvertFrom-Json -ErrorAction SilentlyContinue
    }
    if (-not $script:knowledgeBase) { $script:knowledgeBase = @() }
}

function Save-KnowledgeBase {
    $script:knowledgeBase | ConvertTo-Json -Depth 5 | Set-Content $knowledgeFile -Encoding UTF8
}

function Load-ChatHistory {
    if (Test-Path $historyFile) {
        $script:chatHistory = Get-Content $historyFile -Raw | ConvertFrom-Json -ErrorAction SilentlyContinue
    }
    if (-not $script:chatHistory) { $script:chatHistory = @() }
}

function Get-RelevantKnowledge ($query) {
    $lower = $query.ToLower()
    $matches = $script:knowledgeBase | Where-Object { $_.question.ToLower() -match $lower -or $_.answer.ToLower() -match $lower } | Select-Object -First 3
    return ($matches | ForEach-Object { "Q: $($_.question)`nA: $($_.answer)" }) -join "`n`n"
}

function Try-Teach ($text) {
    if ($text -match "^/teach\s+(.+?)\s*[|¦]\s*(.+)$") {
        $q = $matches[1].Trim()
        $a = $matches[2].Trim()
        $script:knowledgeBase += [PSCustomObject]@{question=$q; answer=$a}
        Save-KnowledgeBase
        return "Learned -> $q : $a"
    }
    return $null
}

function Build-Prompt ($query) {
    $recent = ($script:chatHistory | Select-Object -Last 5 | ForEach-Object { "User: $($_.user)`nAI: $($_.ai)" }) -join "`n"
    $context = Get-RelevantKnowledge $query
    $system = "You are SmartAgent - concise, accurate, helpful offline AI. Use context only when relevant."
    return "<|system|>$system<|end|>`n<|user|>Recent chat:`n$recent`n`nKnowledge:`n$context`n`nAsk: $query<|end|>`n<|assistant|>"
}

function Get-AIResponse ($query) {
    try {
        $body = @{prompt = (Build-Prompt $query); max_tokens = 240} | ConvertTo-Json -Compress
        $resp = Invoke-RestMethod -Uri $serverUrl -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 90
        return $resp.response.Trim()
    } catch {
        return $null
    }
}

# GUI
$form = New-Object System.Windows.Forms.Form
$form.Text = "SmartAgent"
$form.Size = New-Object System.Drawing.Size(980,720)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(18,18,22)
$form.ForeColor = [System.Drawing.Color]::FromArgb(220,220,230)
$form.Font = New-Object System.Drawing.Font("Segoe UI",10)
$form.FormBorderStyle = "Sizable"
$form.MinimumSize = New-Object System.Drawing.Size(720,540)

$statusBar = New-Object System.Windows.Forms.StatusStrip
$statusBar.BackColor = [System.Drawing.Color]::FromArgb(28,28,34)
$statusLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
$statusLabel.Text = "SmartAgent - Phi-3.5 - Knowledge: $($script:knowledgeBase.Count)"
$statusLabel.ForeColor = [System.Drawing.Color]::FromArgb(160,170,180)
$statusBar.Items.Add($statusLabel)
$form.Controls.Add($statusBar)

$chatBox = New-Object System.Windows.Forms.RichTextBox
$chatBox.Dock = "Fill"
$chatBox.BackColor = [System.Drawing.Color]::FromArgb(22,22,28)
$chatBox.ForeColor = [System.Drawing.Color]::FromArgb(225,225,235)
$chatBox.Font = New-Object System.Drawing.Font("Consolas",10.75)
$chatBox.ReadOnly = $true
$chatBox.BorderStyle = "None"
$chatBox.ScrollBars = "Vertical"
$form.Controls.Add($chatBox)

$bottomPanel = New-Object System.Windows.Forms.Panel
$bottomPanel.Dock = "Bottom"
$bottomPanel.Height = 96
$bottomPanel.BackColor = [System.Drawing.Color]::FromArgb(24,24,32)
$form.Controls.Add($bottomPanel)

$inputBox = New-Object System.Windows.Forms.TextBox
$inputBox.Multiline = $true
$inputBox.AcceptsTab = $true
$inputBox.Location = New-Object System.Drawing.Point(16,12)
$inputBox.Size = New-Object System.Drawing.Size(760,68)
$inputBox.BackColor = [System.Drawing.Color]::FromArgb(34,34,42)
$inputBox.ForeColor = [System.Drawing.Color]::WhiteSmoke
$inputBox.Font = New-Object System.Drawing.Font("Segoe UI",11)
$inputBox.BorderStyle = "FixedSingle"
$bottomPanel.Controls.Add($inputBox)

$btnSend = New-Object System.Windows.Forms.Button
$btnSend.Text = "Send"
$btnSend.Location = New-Object System.Drawing.Point(784,12)
$btnSend.Size = New-Object System.Drawing.Size(120,48)
$btnSend.BackColor = [System.Drawing.Color]::FromArgb(0,122,255)
$btnSend.ForeColor = [System.Drawing.Color]::White
$btnSend.FlatStyle = "Flat"
$btnSend.Font = New-Object System.Drawing.Font("Segoe UI",11,[System.Drawing.FontStyle]::Bold)
$btnSend.FlatAppearance.BorderSize = 0
$btnSend.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(30,150,255)
$bottomPanel.Controls.Add($btnSend)

$btnClear = New-Object System.Windows.Forms.Button
$btnClear.Text = "Clear"
$btnClear.Location = New-Object System.Drawing.Point(784,66)
$btnClear.Size = New-Object System.Drawing.Size(120,36)
$btnClear.BackColor = [System.Drawing.Color]::FromArgb(180,40,60)
$btnClear.ForeColor = [System.Drawing.Color]::WhiteSmoke
$btnClear.FlatStyle = "Flat"
$btnClear.Font = New-Object System.Drawing.Font("Segoe UI",10)
$btnClear.FlatAppearance.BorderSize = 0
$btnClear.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(200,60,80)
$bottomPanel.Controls.Add($btnClear)

function AppendMessage($isUser, $message, $timestamp) {
    $chatBox.SelectionStart = $chatBox.TextLength
    $chatBox.SelectionLength = 0

    if ($isUser) {
        $chatBox.SelectionColor = [System.Drawing.Color]::FromArgb(100,180,255)
        $chatBox.AppendText("`n                              $timestamp  You`n")
        $chatBox.SelectionColor = [System.Drawing.Color]::FromArgb(240,240,255)
        $chatBox.AppendText("                              $message`n`n")
    } else {
        $chatBox.SelectionColor = [System.Drawing.Color]::FromArgb(100,255,180)
        $chatBox.AppendText("SmartAgent  $timestamp`n")
        $chatBox.SelectionColor = [System.Drawing.Color]::FromArgb(225,240,235)
        $chatBox.AppendText("$message`n`n")
    }
    $chatBox.ScrollToCaret()
}

function Send-Message {
    if ($null -eq $inputBox -or $inputBox.Text -eq $null) { return }
    $query = $inputBox.Text.Trim()
    if ($query -eq "") { return }

    $ts = Get-Date -Format "HH:mm"
    AppendMessage $true $query $ts

    $teachResult = Try-Teach $query
    if ($teachResult) {
        AppendMessage $false $teachResult $ts
        $statusLabel.Text = "Learned - Knowledge: $($script:knowledgeBase.Count)"
        $inputBox.Text = ""
        return
    }

    $aiResp = Get-AIResponse $query
    if ($null -eq $aiResp) {
        $fb = ($script:knowledgeBase | Where-Object { $_.question -eq $query } | Select-Object -First 1).answer
        $aiResp = if ($fb) { "$fb (knowledge)" } else { "No answer yet - try /teach Q | A" }
    }

    AppendMessage $false $aiResp $ts
    $inputBox.Text = ""
}

$btnSend.Add_Click({ Send-Message })

$inputBox.Add_KeyDown({
    if ($_.KeyCode -eq "Return" -and -not $_.Shift) {
        $_.SuppressKeyPress = $true
        Send-Message
    }
})

$btnClear.Add_Click({ $chatBox.Clear() })

# Init
Load-KnowledgeBase
Load-ChatHistory
$statusLabel.Text = "SmartAgent - Phi-3.5 - Knowledge: $($script:knowledgeBase.Count)"

$form.ShowDialog() | Out-Null