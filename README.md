# Raccoon Games

App Android que junta seus jogos de Steam, Xbox, PlayStation e Epic em um lugar
só: lista de jogos, lista de desejos com link para a loja, reviews e um nível
único somando as conquistas.

A conta Steam é ligada de verdade: jogos, conquistas, lista de desejos e nível
vêm dela. A do Xbox fica para depois. Jogos de PlayStation e Epic são adicionados
à mão e não dão pontos de nível.

> **Versão de teste.** Jogos adicionados à mão e reviews ficam guardados só no
> celular da pessoa, e os avisos ainda não são enviados.

## Baixar

[Baixar o APK mais novo](https://github.com/KaueMB23/Raccoon-Games/raw/main/apk/raccoon-games.apk)
(versão 0.3.2, Android 7 ou mais novo). O link é sempre o mesmo, e cada versão
instala por cima da anterior. Como o app ainda não está na Play Store, o Android
pede permissão para instalar.

## Rodar

Precisa do [Flutter](https://docs.flutter.dev/get-started/install) 3.50 ou mais
novo e do Android SDK.

```sh
flutter pub get
flutter run                  # no celular ou emulador conectado, com dados de exemplo
flutter test                 # testes
```

Para usar contas de verdade, diga o endereço do servidor (pasta `servidor/`):

```sh
flutter build apk --release --dart-define=SERVIDOR=https://endereco-do-servidor
# gera build/app/outputs/flutter-apk/app-release.apk
```

O APK sai assinado com uma chave de teste. Antes de publicar na Play Store é
preciso criar a chave definitiva, que não pode entrar neste repositório.

## Onde fica cada coisa

| Pasta | O que tem |
| --- | --- |
| `lib/telas/` | Uma tela por arquivo. `moldura_das_abas.dart` é a barra com as cinco abas |
| `lib/componentes/` | Peças repetidas: cartões, botões, mascote, xadrez, painel de plataformas |
| `lib/dados/` | Modelos, regra do nível, estado do app, leitura da Steam e os dados de exemplo |
| `lib/tema/` | Cores, letras e medidas do design |
| `lib/rotas.dart` | Endereço de cada tela |
| `assets/` | Capas, ícones, logos, mascote e a fonte |

Os dados entram no app por `Repositorio` (`lib/dados/repositorio.dart`), que tem
duas versões: `steam.dart`, para contas de verdade, e `exemplo.dart`. A leitura
passa pelo servidor porque a chave da Steam não pode vir dentro do aplicativo nem
entrar neste repositório. O app guarda só a sessão que o servidor entrega, no
armazenamento seguro do celular.

## Regra do nível

- Ultra rara vale 150 pontos, rara 60, incomum 25 e comum 10.
- Ir do nível N ao N+1 custa 36 × N pontos até o nível 30. Depois, custa
  1.080 + 2 × (N − 30).
- A mesma conquista em duas plataformas conta uma vez só.
- Cada jogo soma no máximo 3.000 pontos, para ninguém subir só com jogos de
  conquista fácil. Completar um jogo comum costuma dar menos que isso.
- Jogos adicionados à mão não contam.

## Créditos

- Fonte [Gabarito](https://github.com/naipefoundry/gabarito), licença OFL
  (`assets/fontes/OFL.txt`).
- Logos das lojas: [Simple Icons](https://simpleicons.org) 11.0.0. As marcas
  pertencem aos donos.
