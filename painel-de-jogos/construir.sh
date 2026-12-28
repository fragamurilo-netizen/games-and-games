#!/bin/sh
# Gera a pasta pronta para Windows em dist/painel-windows.
set -e
cd "$(dirname "$0")"
D=dist/painel-windows
mkdir -p "$D"
export CGO_ENABLED=0 GOOS=windows GOARCH=amd64
go build -trimpath -ldflags "-s -w -H windowsgui" -o "$D/Painel.exe" .
go build -trimpath -ldflags "-s -w" -o "$D/painel-cli.exe" .
cp LEIA-ME.txt Instalar.cmd "$D/"
