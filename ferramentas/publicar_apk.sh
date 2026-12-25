#!/usr/bin/env bash
# Gera o APK da versão escrita no pubspec.yaml e o apk/versao.json, que é o que
# os aplicativos instalados leem para avisar da atualização. Os dois entram
# juntos no mesmo pull request.
#
# Uso: SERVIDOR=https://endereco-do-servidor CHAVE=/pasta/da/chave ferramentas/publicar_apk.sh
set -euo pipefail
cd "$(dirname "$0")/.."

: "${SERVIDOR:?Diga o endereço do servidor. Sem ele o app abre com dados de exemplo.}"
: "${CHAVE:?Diga a pasta da chave de assinatura. O que ela tem está no README.}"
: "${ANDROID_HOME:?Diga onde está o Android SDK.}"

IFS=+ read -r versao numero < <(sed -n 's/^version: *//p' pubspec.yaml)
publicado=$(sed -n 's/.*"numero": *\([0-9]*\).*/\1/p' apk/versao.json)
if ((numero <= publicado)); then
  echo "O número $numero não é maior que o já publicado, $publicado. Suba a versão no pubspec.yaml." >&2
  exit 1
fi

flutter build apk --release \
  --target-platform android-arm,android-arm64 \
  --dart-define="SERVIDOR=$SERVIDOR"
novo=build/app/outputs/flutter-apk/app-release.apk

# O Flutter assina com uma chave qualquer de teste. Aqui entra a definitiva, com a
# linhagem que prova que ela substitui a chave de teste das versões até a 0.4.3. O
# Android 8 ou mais antigo não entende a troca e continua conferindo a antiga.
apksigner=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
"$apksigner" sign \
  --ks "$CHAVE/chave-de-teste.keystore" --ks-pass pass:android \
  --next-signer --ks "$CHAVE/raccoon-games.p12" --ks-pass "file:$CHAVE/senha.txt" \
  --lineage "$CHAVE/linhagem.bin" --rotation-min-sdk-version 28 \
  --v4-signing-enabled false "$novo"

# Se quem assinou o APK publicado não estiver na linhagem do novo, o Android recusa
# a atualização em todos os celulares.
resumos() { sed -n 's/.*certificate SHA-256 digest: //p'; }
publicada=$("$apksigner" verify --min-sdk-version 28 --print-certs apk/raccoon-games.apk | resumos)
linhagem=$("$apksigner" lineage --in "$novo" --print-certs | resumos)
if [[ -z $publicada ]] || ! grep -qxF "$publicada" <<<"$linhagem"; then
  echo "O Android não aceitaria este APK como atualização do publicado: a chave é outra." >&2
  exit 1
fi

cp "$novo" apk/raccoon-games.apk
printf '{\n  "versao": "%s",\n  "numero": %d,\n  "tamanho": %d,\n  "sha256": "%s"\n}\n' \
  "$versao" "$numero" "$(stat -c %s "$novo")" "$(sha256sum "$novo" | cut -d' ' -f1)" \
  > apk/versao.json
echo "Versão $versao ($numero) pronta em apk/."
