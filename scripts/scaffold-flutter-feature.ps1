param(
  [Parameter(Mandatory = $true)]
  [ValidatePattern('^[a-z0-9][a-z0-9-]*$')]
  [string]$Name,

  [string]$Title = ''
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$FeatureTitle = if ([string]::IsNullOrWhiteSpace($Title)) { $Name } else { $Title }
$ClassPrefix = ((($Name -split '-') | ForEach-Object {
  if ($_.Length -eq 0) { '' } else { $_.Substring(0, 1).ToUpperInvariant() + $_.Substring(1) }
}) -join '')
$DocsDir = Join-Path $RepoRoot "docs\flutter\features"
$FeatureDoc = Join-Path $DocsDir "$Name.md"
$FlutterDir = Join-Path $RepoRoot "flutter\lib"
$ScreenDir = Join-Path $FlutterDir "screens\$Name"
$WidgetDir = Join-Path $FlutterDir "widgets\$Name"

function New-FileIfMissing {
  param(
    [string]$Path,
    [string]$Content
  )
  if (Test-Path $Path) {
    Write-Host "exists: $Path"
    return
  }
  $parent = Split-Path -Parent $Path
  if (!(Test-Path $parent)) {
    New-Item -ItemType Directory -Path $parent -Force | Out-Null
  }
  Set-Content -Path $Path -Value $Content -Encoding utf8
  Write-Host "created: $Path"
}

$doc = @"
# Flutter Feature Contract: $FeatureTitle

## Scope

- TODO: Define the user-facing feature.
- TODO: Define what is out of scope.

## Web References

- TODO: `frontend/src/...`

## BeeCount Flutter References

- TODO: `reference/BeeCount/lib/...`

## Flutter Targets

- TODO: `flutter/lib/screens/$Name/...`
- TODO: `flutter/lib/widgets/$Name/...`
- TODO: providers/repositories/models as needed.

## UI Contract

- TODO: Page hierarchy.
- TODO: Interaction order.
- TODO: MD3 widgets to use.
- TODO: Mobile layout behavior.

## Data Contract

- visitor:
- demo:
- real:
- API/provider/repository contracts:

## Localization Contract

- TODO: List user-facing strings.
- TODO: List forbidden hardcoded English strings.

## Validation

Minimum:

```powershell
F:\dev\flutter-sdk\flutter\bin\cache\dart-sdk\bin\dart.exe format flutter/lib
git diff --check
F:\dev\flutter-sdk\flutter\bin\flutter.bat analyze lib
```

Preview:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart
```

## Non-Goals

- TODO
"@

$screen = @"
import 'package:flutter/material.dart';

class ${ClassPrefix}Screen extends StatelessWidget {
  const ${ClassPrefix}Screen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text('$FeatureTitle'),
      ),
    );
  }
}
"@

$widget = @"
import 'package:flutter/material.dart';

class ${ClassPrefix}Panel extends StatelessWidget {
  const ${ClassPrefix}Panel({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
"@

New-FileIfMissing -Path $FeatureDoc -Content $doc
New-FileIfMissing -Path (Join-Path $ScreenDir "${Name}_screen.dart") -Content $screen
New-FileIfMissing -Path (Join-Path $WidgetDir "${Name}_panel.dart") -Content $widget

Write-Host ""
Write-Host "Next steps:"
Write-Host "1. Fill $FeatureDoc before implementation."
Write-Host "2. Add Web/BeeCount paths to docs/flutter/COMPONENT_MAP.md."
Write-Host "3. Run focused format/analyze after implementation."
