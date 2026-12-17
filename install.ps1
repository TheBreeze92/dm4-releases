# DM4 installer for Windows: irm https://raw.githubusercontent.com/TheBreeze92/dm4-releases/main/install.ps1 | iex
# With a key (the welcome page after payment adds it): $env:DM4_KEY='DM4-...'; irm https://raw.githubusercontent.com/TheBreeze92/dm4-releases/main/install.ps1 | iex
# Downloads the latest DM4 into your own apps folder (no admin needed), adds it to the Start menu and desktop, and opens it.
# A file PowerShell downloads never gets Windows' "from the internet" mark, so SmartScreen has nothing to warn about.
& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue' # Windows PowerShell's progress bar makes big downloads crawl
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 # TLS 1.2 for GitHub

  $key = if ($args.Count -gt 0) { "$($args[0])" } else { "$env:DM4_KEY" }
  $key = $key.Trim()
  if ($key -and $key -notmatch '^DM4-[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$') {
    Write-Host "That key doesn't look right. Copy the whole line from your welcome page again." -ForegroundColor Red; return
  }

  $cpu = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
  $arch = @{ AMD64 = 'x64'; ARM64 = 'arm64' }[$cpu]
  if (-not $arch -or [Environment]::OSVersion.Version.Major -lt 10) {
    Write-Host "DM4 needs 64-bit Windows 10 or 11." -ForegroundColor Red; return
  }

  $dest = if ($env:DM4_DEST) { $env:DM4_DEST } else { Join-Path $env:LOCALAPPDATA 'Programs\DM4' }
  $url = if ($env:DM4_ZIP) { $env:DM4_ZIP } else { "https://github.com/TheBreeze92/dm4-releases/releases/latest/download/DM4-win-$arch.zip" }
  $tmp = Join-Path ([IO.Path]::GetTempPath()) "dm4-install-$([guid]::NewGuid())"
  New-Item -ItemType Directory -Path $tmp | Out-Null
  try {
    Write-Host 'Downloading DM4...'
    $zip = Join-Path $tmp 'DM4.zip'
    if (Test-Path -LiteralPath $url) { Copy-Item -LiteralPath $url $zip } else { Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip }

    # an open DM4 holds its files, so close it first
    Get-Process DM4 -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$dest\*" } | Stop-Process -Force
    Start-Sleep -Milliseconds 500
    if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
    New-Item -ItemType Directory -Path $dest | Out-Null
    # Windows' own tar unzips far faster than Expand-Archive
    $tar = Join-Path $env:SystemRoot 'System32\tar.exe'
    if ($env:SystemRoot -and (Test-Path -LiteralPath $tar)) { & $tar -xf $zip -C $dest; if ($LASTEXITCODE) { throw "unzip failed ($LASTEXITCODE)" } }
    else { Expand-Archive -LiteralPath $zip -DestinationPath $dest -Force }
    $exe = Join-Path $dest 'DM4.exe'
    if (-not (Test-Path -LiteralPath $exe)) { throw 'the download was incomplete' }
    Get-ChildItem -LiteralPath $dest -Recurse -File | Unblock-File # belt and braces: no "from the internet" mark anywhere

    if (-not $env:DM4_NO_SHORTCUTS) {
      $shell = New-Object -ComObject WScript.Shell
      foreach ($dir in @([Environment]::GetFolderPath('Programs'), [Environment]::GetFolderPath('Desktop'))) {
        $lnk = $shell.CreateShortcut((Join-Path $dir 'DM4.lnk'))
        $lnk.TargetPath = $exe; $lnk.WorkingDirectory = $dest; $lnk.Description = 'DM4 by Delam Audio'
        $lnk.Save()
      }
    }

    if ($key) {
      $lic = if ($env:DM4_LICENCE_DIR) { $env:DM4_LICENCE_DIR } else { Join-Path $env:APPDATA 'DM4' }
      New-Item -ItemType Directory -Path $lic -Force | Out-Null
      [IO.File]::WriteAllText((Join-Path $lic 'licence.txt'), $key) # no BOM, same as the Mac file
      Write-Host 'Your key is in. DM4 opens unlocked.'
    }

    Write-Host "DM4 is installed. It's in your Start menu and on your desktop. Opening it now." -ForegroundColor Green
    if (-not $env:DM4_NO_OPEN) { Start-Process -FilePath $exe }
  } catch {
    Write-Host "DM4 didn't install: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Run the line again. If it still fails, email rjjames92@gmail.com with this message.'
  } finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
} @args
