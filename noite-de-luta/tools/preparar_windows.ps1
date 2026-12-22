#requires -Version 5.1
# CagePulse MMA no Windows. Pode ser executado de Downloads ou de um clone.
[CmdletBinding()]
param(
    [string]$Pasta,
    [string]$Godot,
    [switch]$SoSincronizar,
    [switch]$Offline,
    [switch]$Previa
)

Set-StrictMode -Version 3.0
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Este assistente é para Windows 10 e 11.' }
if (($Offline -or $Previa) -and $SoSincronizar) { throw 'Escolha um único modo de execução.' }

$Repo = 'https://github.com/fragamurilo-netizen/games-and-games.git'
$Branch = 'codex/ndl-197-luz'
$StoreId = '9PLM9XGG6VKS'

function Confirmar-CagePulse([string]$Pergunta) {
    return (Read-Host "$Pergunta [s/N]") -match '^\s*(s|sim)\s*$'
}

function Buscar-GitCagePulse {
    $cmd = Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    foreach ($base in @("$env:LOCALAPPDATA\Programs", $env:ProgramFiles, $env:ProgramW6432)) {
        if ($base -and (Test-Path -LiteralPath "$base\Git\cmd\git.exe" -PathType Leaf)) {
            return "$base\Git\cmd\git.exe"
        }
    }
}

function Buscar-CloneCagePulse([string]$Inicio) {
    if (-not (Test-Path -LiteralPath $Inicio)) { return }
    $dir = Get-Item -LiteralPath $Inicio
    if (-not $dir.PSIsContainer) { $dir = $dir.Directory }
    while ($dir) {
        if (Test-Path -LiteralPath (Join-Path $dir.FullName '.git')) { return $dir.FullName }
        $dir = $dir.Parent
    }
}

function Executar-GitCagePulse {
    & $GitExe -C $Raiz @args
    if ($LASTEXITCODE -ne 0) { throw "O Git não concluiu a operação. Confira a mensagem acima e a conta com acesso ao projeto." }
}

function Atualizar-CagePulse {
    $origem = Executar-GitCagePulse remote get-url origin
    if ($origem -notmatch '^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)fragamurilo-netizen/games-and-games(\.git)?/?$') {
        throw 'Este origin aponta para outro repositório. Confira a pasta informada.'
    }
    $atual = Executar-GitCagePulse branch --show-current
    if ($Offline) {
        if ($atual -cne $Branch) { throw "A cópia está em '$atual'. Selecione $Branch antes de usar -Offline." }
        return
    }
    $estado = Executar-GitCagePulse status --porcelain '--untracked-files=normal'
    $gitDir = Executar-GitCagePulse rev-parse --absolute-git-dir
    foreach ($marco in @('MERGE_HEAD','CHERRY_PICK_HEAD','REVERT_HEAD','rebase-apply','rebase-merge','sequencer','BISECT_START')) {
        if (Test-Path -LiteralPath (Join-Path $gitDir $marco)) {
            throw 'Há uma operação do Git em andamento. Conclua essa operação antes de sincronizar.'
        }
    }
    if ($estado) {
        if ($atual -cne $Branch) { throw "A cópia local continua em '$atual'. Confira as alterações e selecione $Branch para abrir o jogo." }
        if ($SoSincronizar) { throw 'Há alterações locais. A sincronização foi cancelada para preservá-las.' }
        Write-Warning 'Há alterações locais. O assistente vai usar a versão do PC sem atualizar o código.'
        return
    }
    if ($atual -cne $Branch -and -not (Confirmar-CagePulse "A pasta está em '$atual'. Trocar para $($Branch)?")) {
        throw 'A pasta continua na revisão anterior.'
    }
    $remoto = "refs/remotes/origin/$Branch"
    Executar-GitCagePulse fetch --no-tags origin "refs/heads/$($Branch):$remoto"
    if ($atual -cne $Branch) {
        $existe = Executar-GitCagePulse branch --list $Branch
        if ($existe) {
            Executar-GitCagePulse switch --no-overwrite-ignore $Branch
        } else {
            Executar-GitCagePulse switch --no-overwrite-ignore -c $Branch $remoto
        }
    }
    $distancia = (Executar-GitCagePulse rev-list --left-right --count "HEAD...$remoto") -split '\s+'
    if ([int]$distancia[0] -gt 0) {
        if ([int]$distancia[1] -gt 0) { throw 'As duas cópias têm commits próprios. Revise a divergência com o Codex antes de integrar.' }
        Write-Warning 'O PC tem commits que ainda não foram enviados. O assistente os manteve locais.'
    } elseif ([int]$distancia[1] -gt 0) {
        Executar-GitCagePulse merge --ff-only --no-autostash --no-overwrite-ignore $remoto
    }
}

function Obter-GodotCagePulse {
    if ($Godot) {
        $escolhido = Get-Item -LiteralPath $Godot
        if ($escolhido.Extension -ne '.exe' -or $escolhido.PSIsContainer) { throw 'Informe o executável do Godot 4.7.2 com -Godot.' }
        return $escolhido.FullName
    }
    # SHA-256 dos ZIPs da release 4.7.2-stable no repositório oficial do Godot.
    $versao = '4.7.2'
    $arquitetura = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    $plataforma = switch ($arquitetura) {
        'AMD64' { 'win64' }
        'ARM64' { 'windows_arm64' }
        'x86'   { 'win32' }
        default { throw 'Arquitetura desconhecida. Informe o executável com -Godot.' }
    }
    $sha = @{
        win64 = '731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953'
        windows_arm64 = '2d206e0b1d2366eb3508971c670c52333dcd7218b818102d77ca7ceaa86892ba'
        win32 = '187ff56a73e6fc4b82ed22a87d72915a63c74abc9defe8b2e29a0098b5f8eea2'
    }
    $nome = "Godot_v$versao-stable_$plataforma.exe"
    $destino = Join-Path $env:LOCALAPPDATA "CagePulse\Godot\$versao\$plataforma"
    $executavel = Join-Path $destino $nome
    if (Test-Path -LiteralPath $executavel -PathType Leaf) { return $executavel }
    foreach ($cmd in @(Get-Command -Name @($nome, 'godot.exe') -CommandType Application -ErrorAction SilentlyContinue)) {
        if ((Get-Item -LiteralPath $cmd.Source).VersionInfo.ProductVersion -match '^4\.7\.2(\D|$)') { return $cmd.Source }
    }
    if ($Offline -or -not (Confirmar-CagePulse "Baixar o Godot $versao portátil do GitHub oficial e extrair em $($destino)?")) {
        throw 'Use -Godot para indicar seu editor já instalado.'
    }
    $url = "https://github.com/godotengine/godot/releases/download/$versao-stable/$nome.zip"
    $zip = Join-Path ([IO.Path]::GetTempPath()) ("godot-" + [guid]::NewGuid().ToString('N') + '.zip')
    try {
        Invoke-WebRequest -Uri $url -UseBasicParsing -OutFile $zip
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $sha[$plataforma]) {
            throw 'O SHA-256 do download divergiu da release oficial. Extração cancelada.'
        }
        Expand-Archive -LiteralPath $zip -DestinationPath $destino
    } finally {
        if (Test-Path -LiteralPath $zip -PathType Leaf) { Remove-Item -LiteralPath $zip }
    }
    if (-not (Test-Path -LiteralPath $executavel -PathType Leaf)) { throw 'O Godot não foi localizado após a extração.' }
    return $executavel
}

$GitExe = Buscar-GitCagePulse
$Winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $GitExe) {
    if ($Offline -or -not $Winget -or -not (Confirmar-CagePulse 'Instalar o Git para seu usuário pelo WinGet?')) {
        throw 'Instale o Git para Windows em https://git-scm.com/downloads/win e tente novamente.'
    }
    & $Winget.Source install --exact --id Git.Git --source winget --scope user
    if ($LASTEXITCODE -ne 0) { throw 'Não foi possível concluir a instalação do Git para seu usuário.' }
    $GitExe = Buscar-GitCagePulse
    if (-not $GitExe) { throw 'Reabra o PowerShell para reconhecer o Git e execute o assistente de novo.' }
}

if ($Pasta) {
    $dest = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Pasta)
    $Raiz = Buscar-CloneCagePulse $dest
} else {
    $dest = Join-Path $env:USERPROFILE 'source\games-and-games'
    $Raiz = Buscar-CloneCagePulse $PSScriptRoot
    if (-not $Raiz) { $Raiz = Buscar-CloneCagePulse (Get-Location).Path }
    if (-not $Raiz) { $Raiz = Buscar-CloneCagePulse $dest }
}

if ($Raiz) {
    Write-Host "Repositório encontrado em $Raiz"
    Atualizar-CagePulse
} else {
    if ($Offline) { throw 'Informe com -Pasta uma cópia local do repositório.' }
    if (Test-Path -LiteralPath $dest) {
        if (-not (Test-Path -LiteralPath $dest -PathType Container) -or (Get-ChildItem -LiteralPath $dest -Force | Select-Object -First 1)) {
            throw 'A pasta contém arquivos e não é um clone. Informe outra pasta com -Pasta.'
        }
    }
    if (-not (Confirmar-CagePulse "Clonar $Repo em $dest no branch $($Branch)?")) { return }
    & $GitExe clone '--filter=blob:none' --sparse --single-branch --branch $Branch $Repo $dest
    if ($LASTEXITCODE -ne 0) { throw 'O clone não terminou. Confira a conexão e a conta do GitHub.' }
    $Raiz = $dest
    # Mantém as fichas usadas pelas sondas. Os arquivos da raiz e de
    # noite-de-luta, inclusive project.godot, já entram no modo cone.
    $pastas = @(
        '.github', 'noite-de-luta/assets', 'noite-de-luta/data', 'noite-de-luta/docs',
        'noite-de-luta/scenes', 'noite-de-luta/scripts', 'noite-de-luta/tests', 'noite-de-luta/tools',
        'noite-de-luta/imagens/1.15.0', 'noite-de-luta/imagens/1.16.0/visual'
    )
    Executar-GitCagePulse sparse-checkout set --cone @pastas
}

$Projeto = Join-Path $Raiz 'noite-de-luta'
$Arquivo = Join-Path $Projeto 'project.godot'
$faltamPastas = @('assets', 'data', 'scripts', 'scenes') | Where-Object {
    -not (Test-Path -LiteralPath (Join-Path $Projeto $_) -PathType Container)
}
if ($faltamPastas -or -not (Test-Path -LiteralPath $Arquivo -PathType Leaf)) {
    throw 'Projeto incompleto. Em um clone parcial, use git sparse-checkout add noite-de-luta na raiz do repositório.'
}
Write-Host "Pasta do jogo para o Codex    $Projeto"
Write-Host "Projeto do Godot              $Arquivo"
if (-not $Offline) { Executar-GitCagePulse log -1 --oneline }
if ($SoSincronizar) { return }

$Editor = Obter-GodotCagePulse
if ($Previa) {
    $demo = Join-Path $Projeto 'tools\previa_luta.gd'
    if (-not (Test-Path -LiteralPath $demo -PathType Leaf)) {
        throw 'Prévia ausente. Confira se a cópia inclui tools e a versão 3.0.0 ou posterior.'
    }
    Write-Host 'Importando o projeto. A primeira execução pode demorar.'
    $importar = Start-Process -FilePath $Editor -WorkingDirectory $Projeto -ArgumentList '--headless','--path','.','--import' -PassThru -Wait
    if ($importar.ExitCode -ne 0) { throw 'Falha na importação. Abra o Godot para ver os erros.' }
    Start-Process -FilePath $Editor -WorkingDirectory $Projeto -ArgumentList '--path','.','--resolution','888x600','--script','res://tools/previa_luta.gd'
    return
}
if (-not $Offline -and -not (Get-Command -Name @('codex.exe', 'codex.cmd') -CommandType Application -ErrorAction SilentlyContinue)) {
    $instalado = $false
    if (Get-Command Get-AppxPackage -ErrorAction SilentlyContinue) {
        $instalado = [bool](Get-AppxPackage -Name 'OpenAI.Codex' -ErrorAction SilentlyContinue)
    }
    if (-not $instalado -and (Confirmar-CagePulse 'Instalar o aplicativo Codex (ChatGPT) pela Microsoft Store?')) {
        if ($Winget) {
            & $Winget.Source install --id $StoreId --source msstore --no-upgrade
            if ($LASTEXITCODE -ne 0) { Write-Warning 'Confira o Codex no menu Iniciar ou na Microsoft Store.' }
        } else {
            Start-Process "ms-windows-store://pdp/?ProductId=$StoreId"
        }
    }
}
if (Confirmar-CagePulse 'Abrir o projeto no editor do Godot?') {
    Start-Process -FilePath $Editor -WorkingDirectory $Projeto -ArgumentList '--editor','--path','.'
}
