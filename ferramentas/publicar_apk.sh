#!/usr/bin/env bash
# Gera o APK da versão escrita no pubspec.yaml e o apk/versao.json, que é o que
# os aplicativos instalados leem para avisar da atualização. Os dois entram
# juntos no mesmo pull request.
#
# Uso: SERVIDOR=https://endereco-do-servidor ferramentas/publicar_apk.sh
set -euo pipefail
cd "$(dirname "$0")/.."

: "${SERVIDOR:?Diga o endereço do servidor. Sem ele o app abre com dados de exemplo.}"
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

# Com outra chave, o Android recusa a atualização em todos os celulares.
apksigner=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
chave() { "$apksigner" verify --print-certs "$1" | sed -n 's/.*certificate SHA-256 digest: //p'; }
if [[ $(chave "$novo") != "$(chave apk/raccoon-games.apk)" ]]; then
  echo "Este APK saiu com uma chave diferente da publicada. Copie a chave de teste para ~/.android/debug.keystore." >&2
  exit 1
fi

cp "$novo" apk/raccoon-games.apk
printf '{\n  "versao": "%s",\n  "numero": %d,\n  "tamanho": %d,\n  "sha256": "%s"\n}\n' \
  "$versao" "$numero" "$(stat -c %s "$novo")" "$(sha256sum "$novo" | cut -d' ' -f1)" \
  > apk/versao.json
echo "Versão $versao ($numero) pronta em apk/."
