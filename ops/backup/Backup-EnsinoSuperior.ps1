<#
.SYNOPSIS
  Backup lógico completo do banco ensino_superior (ambiente local/desenvolvimento),
  com verificação de integridade, retenção e teste de restore opcional.

.DESCRIPTION
  1. Gera um dump completo com mysqldump (tabelas, dados, views, procedures,
     functions, triggers e posição do binlog para recuperação point-in-time).
  2. Grava o hash SHA-256 do dump e compacta em .zip.
  3. Com -TestarRestore: restaura o dump em um banco temporário, compara a estrutura
     e a quantidade de linhas com o banco original e apaga o banco temporário.
  4. Remove backups mais antigos que -RetencaoDias.

  A senha nunca aparece na linha de comando nem no histórico: ela é pedida de forma
  oculta e gravada só durante a execução em um arquivo temporário acessível apenas
  pelo usuário atual, apagado no final. Para execução agendada, use -LoginPath com
  um login criado no mysql_config_editor (ver docs/dba/02-backup-restore.md).

.EXAMPLE
  .\ops\backup\Backup-EnsinoSuperior.ps1 -TestarRestore

.EXAMPLE
  .\ops\backup\Backup-EnsinoSuperior.ps1 -LoginPath backup -RetencaoDias 14
#>
param(
  [string]$Destino      = (Join-Path $env:USERPROFILE 'Backups\ensino_superior'),
  [int]   $RetencaoDias = 14,
  [switch]$TestarRestore,
  [string]$LoginPath,
  [string]$Usuario      = 'root',
  [string]$MysqlBin     = 'C:\Program Files\MySQL\MySQL Server 8.4\bin'
)

$ErrorActionPreference = 'Stop'
$banco      = 'ensino_superior'
$bancoTeste = 'ensino_superior_restore_teste'
$mysql      = Join-Path $MysqlBin 'mysql.exe'
$mysqldump  = Join-Path $MysqlBin 'mysqldump.exe'
$cnf        = $null

function Write-Etapa([string]$texto) {
  Write-Host ("[{0:HH:mm:ss}] {1}" -f (Get-Date), $texto) -ForegroundColor Cyan
}

# Executa o cliente mysql e devolve a saída (uma linha por resultado, sem cabeçalho)
function Invoke-Mysql([string]$sql, [string]$db = '') {
  $argumentos = @($script:auth + @('--default-character-set=utf8mb4', '-N', '-B', '-e', $sql))
  if ($db) { $argumentos += $db }
  $saida = & $mysql @argumentos
  if ($LASTEXITCODE -ne 0) { throw "Falha no mysql (código $LASTEXITCODE) executando: $sql" }
  return $saida
}

# Resumo da estrutura e dos dados de um banco, para comparar original x restaurado
function Get-ResumoBanco([string]$db) {
  $resumo = [ordered]@{}
  $objetos = Invoke-Mysql @"
SELECT 'tabelas',    COUNT(*) FROM information_schema.TABLES   WHERE TABLE_SCHEMA='$db' AND TABLE_TYPE='BASE TABLE'
UNION ALL SELECT 'views',      COUNT(*) FROM information_schema.VIEWS    WHERE TABLE_SCHEMA='$db'
UNION ALL SELECT 'functions',  COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA='$db' AND ROUTINE_TYPE='FUNCTION'
UNION ALL SELECT 'procedures', COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA='$db' AND ROUTINE_TYPE='PROCEDURE'
UNION ALL SELECT 'triggers',   COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA='$db'
UNION ALL SELECT 'constraints',COUNT(*) FROM information_schema.TABLE_CONSTRAINTS WHERE CONSTRAINT_SCHEMA='$db'
UNION ALL SELECT 'indices',    COUNT(DISTINCT TABLE_NAME, INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='$db'
"@
  foreach ($linha in $objetos) { $c = $linha -split "`t"; $resumo[$c[0]] = [int]$c[1] }

  $tabelas = Invoke-Mysql "SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA='$db' AND TABLE_TYPE='BASE TABLE' ORDER BY TABLE_NAME"
  foreach ($t in $tabelas) {
    $resumo["linhas.$t"] = [int](Invoke-Mysql "SELECT COUNT(*) FROM ``$t``" $db)
  }
  return $resumo
}

try {
  if (-not (Test-Path $mysqldump)) { throw "mysqldump não encontrado em $MysqlBin" }
  New-Item -ItemType Directory -Force -Path $Destino | Out-Null

  # ---------------------------------------------------------------- autenticação
  if ($LoginPath) {
    $script:auth = @("--login-path=$LoginPath")
  } else {
    $senhaSegura = Read-Host "Senha do usuário '$Usuario' do MySQL" -AsSecureString
    $bstr  = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($senhaSegura)
    $senha = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)

    # arquivo de opções temporário, com permissão só para o usuário atual
    $cnf = Join-Path $env:TEMP ("mysql_{0}.cnf" -f [guid]::NewGuid().ToString('N'))
    New-Item -ItemType File -Path $cnf | Out-Null
    & icacls.exe $cnf /inheritance:r /grant:r "$($env:USERNAME):(R,W,D)" | Out-Null
    $senhaEsc = $senha.Replace('\', '\\').Replace('"', '\"')
    $conteudo = "[client]`r`nuser=$Usuario`r`npassword=`"$senhaEsc`"`r`nhost=localhost`r`n"
    [IO.File]::WriteAllText($cnf, $conteudo, (New-Object Text.UTF8Encoding $false))
    Remove-Variable senha, senhaEsc, conteudo
    $script:auth = @("--defaults-extra-file=$cnf")
  }

  # ---------------------------------------------------------------- backup
  $stamp   = Get-Date -Format 'yyyyMMdd_HHmmss'
  $arqSql  = Join-Path $Destino "${banco}_$stamp.sql"
  $arqZip  = "$arqSql.zip"

  Write-Etapa "Gerando dump completo de '$banco'..."
  & $mysqldump @script:auth `
      --default-character-set=utf8mb4 `
      --single-transaction `
      --routines --triggers --events `
      --source-data=2 `
      --no-tablespaces `
      --hex-blob `
      "--result-file=$arqSql" `
      $banco
  if ($LASTEXITCODE -ne 0) { throw "mysqldump falhou (código $LASTEXITCODE)" }

  $tamanho = (Get-Item $arqSql).Length
  if ($tamanho -lt 1KB) { throw "Dump suspeito: apenas $tamanho bytes" }
  if (-not (Select-String -Path $arqSql -Pattern '^-- Dump completed' -Quiet)) {
    throw 'Dump incompleto: marcador "Dump completed" não encontrado'
  }
  $hash = (Get-FileHash -Path $arqSql -Algorithm SHA256).Hash
  Write-Etapa ("Dump OK: {0:N0} KB, SHA-256 {1}" -f ($tamanho / 1KB), $hash)

  # ---------------------------------------------------------------- teste de restore
  if ($TestarRestore) {
    Write-Etapa "Restaurando em '$bancoTeste' para validar o backup..."
    Invoke-Mysql "DROP DATABASE IF EXISTS ``$bancoTeste``; CREATE DATABASE ``$bancoTeste`` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;" | Out-Null
    Invoke-Mysql ("source " + ($arqSql -replace '\\', '/')) $bancoTeste | Out-Null

    $original    = Get-ResumoBanco $banco
    $restaurado  = Get-ResumoBanco $bancoTeste
    $divergencias = 0
    foreach ($item in $original.Keys) {
      $ok = $original[$item] -eq $restaurado[$item]
      if (-not $ok) { $divergencias++ }
      Write-Host ("  {0,-28} original={1,-6} restaurado={2,-6} {3}" -f $item, $original[$item], $restaurado[$item], $(if ($ok) { 'OK' } else { 'DIVERGENTE' }))
    }

    # as views restauradas precisam apontar para o próprio banco, não para o original
    $viewsCruzadas = [int](Invoke-Mysql "SELECT COUNT(*) FROM information_schema.VIEWS WHERE TABLE_SCHEMA='$bancoTeste' AND VIEW_DEFINITION LIKE '%``$banco``.%'")
    Write-Host ("  {0,-28} {1}" -f 'views apontando p/ original', $(if ($viewsCruzadas -eq 0) { 'nenhuma - OK' } else { "$viewsCruzadas - DIVERGENTE" }))
    if ($viewsCruzadas -ne 0) { $divergencias++ }

    # as rotinas restauradas precisam funcionar
    $cpf = Invoke-Mysql "SELECT fn_valida_cpf('52998224725')" $bancoTeste
    Write-Host ("  {0,-28} {1}" -f 'fn_valida_cpf restaurada', $(if ($cpf -eq '1') { 'OK' } else { 'DIVERGENTE' }))
    if ($cpf -ne '1') { $divergencias++ }

    Invoke-Mysql "DROP DATABASE ``$bancoTeste``;" | Out-Null
    if ($divergencias -gt 0) { throw "Teste de restore encontrou $divergencias divergência(s); o backup foi mantido para análise: $arqSql" }
    Write-Etapa 'Teste de restore OK (banco temporário removido)'
  }

  # ---------------------------------------------------------------- compactação e hash
  Compress-Archive -Path $arqSql -DestinationPath $arqZip -CompressionLevel Optimal
  Remove-Item $arqSql
  "$hash  $(Split-Path $arqSql -Leaf)" | Set-Content -Path "$arqZip.sha256" -Encoding ASCII
  Write-Etapa ("Backup salvo: {0} ({1:N0} KB)" -f $arqZip, ((Get-Item $arqZip).Length / 1KB))

  # ---------------------------------------------------------------- retenção
  $limite  = (Get-Date).AddDays(-$RetencaoDias)
  $antigos = Get-ChildItem -Path $Destino -File |
             Where-Object { $_.Name -like "${banco}_*.sql.zip*" -and $_.LastWriteTime -lt $limite }
  foreach ($a in $antigos) { Remove-Item $a.FullName; Write-Etapa "Retenção: removido $($a.Name)" }
}
finally {
  if ($cnf -and (Test-Path $cnf)) { Remove-Item $cnf -Force }
}
