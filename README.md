# Raccoon Games

App Android que junta seus jogos de Steam, Xbox, PlayStation e Epic em um lugar
só: lista de jogos, lista de desejos com link para a loja, reviews e um nível
único somando as conquistas.

As contas da Steam, do Xbox e do PlayStation são ligadas de verdade: jogos, conquistas
e nível vêm delas, e a lista de desejos vem da Steam. Do Xbox e do PlayStation só
aparecem os jogos que a pessoa já abriu. Os da Epic são adicionados à mão e não dão
pontos de nível.

A conta no app é a da Steam, e as outras são ligadas a ela no Perfil. O PlayStation não
tem login para outros aplicativos: a pessoa diz o ID online, deixa o histórico de jogos
visível e prova que a conta é dela com um código no perfil.

Na conta da Steam ficam guardados os amigos, as reviews e os jogos adicionados à mão,
para nada se perder ao trocar de celular. Todo mundo vê nome,
foto, nível, conquistas, casos encerrados e reviews dos outros. A lista de jogos só
aparece para amigos ou se a pessoa deixar o perfil público.

Qualquer pessoa pode denunciar uma review, que some para ela na hora. Quem criou o app
vê as denúncias na aba Reviews e decide se a review sai do ar para todo mundo.

O app avisa no celular quando você ganha uma conquista, sobe de nível ou quando um
jogo da sua lista de desejos entra em promoção. Cada aviso liga e desliga no Perfil.

## Baixar

[Baixar o APK mais novo](https://github.com/KaueMB23/Raccoon-Games/raw/main/apk/raccoon-games.apk)
(Android 7 ou mais novo). O link é sempre o mesmo, e cada versão instala por cima
da anterior. Como o app ainda não está na Play Store, o Android pede permissão
para instalar.

Da versão 0.4.0 em diante, o próprio app avisa quando há atualização, baixa e
instala. No Android 12 ou mais novo, da versão seguinte à 0.4.1 em diante, isso
acontece sem a tela de confirmação do Android, que mesmo assim só aceita um APK
assinado com a mesma chave. O Play Protect ainda pode pedir para analisar cada
versão nova.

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

Esse APK sai assinado com uma chave de teste e não serve para atualizar o app
publicado. Para publicar, siga a próxima parte.

## Publicar uma versão

1. Suba a versão no `pubspec.yaml`. O número depois do `+` tem que crescer: é ele
   que diz ao app qual versão é mais nova.
2. Rode `SERVIDOR=https://endereco-do-servidor CHAVE=/pasta/da/chave
   ferramentas/publicar_apk.sh`. Ele gera e assina `apk/raccoon-games.apk`, gera
   `apk/versao.json` e para se os celulares fossem recusar a atualização.
3. Leve os dois arquivos para a `main` no mesmo pull request. Os aplicativos
   instalados avisam da versão nova na próxima vez que forem abertos.

O GitHub guarda cópias desses arquivos por até 5 minutos. Se logo depois de
publicar o app disser que a versão ainda está sendo publicada, é isso.

A pasta da chave tem `raccoon-games.p12`, `senha.txt`, `linhagem.bin` e
`chave-de-teste.keystore`. Ela fica com a pessoa dona do app e **nunca entra neste
repositório**, que é público. Sem ela não dá mais para atualizar o app de quem já
instalou. Até a 0.4.3 o app usava a chave de teste. A linhagem é o que deixa esses
celulares passarem para a definitiva sem desinstalar (Android 9 ou mais novo).

A pasta `apk/` e os campos de `versao.json` não podem mudar de nome, senão os
aplicativos já instalados param de receber o aviso.

**Antes da Play Store:** ela proíbe aplicativos que se atualizam por fora. Tire as
permissões `REQUEST_INSTALL_PACKAGES` e `UPDATE_PACKAGES_WITHOUT_USER_ACTION` do
`AndroidManifest.xml` e a faixa de `lib/componentes/aviso_de_atualizacao.dart`.

## Onde fica cada coisa

| Pasta | O que tem |
| --- | --- |
| `lib/telas/` | Uma tela por arquivo. `moldura_das_abas.dart` é a barra com as cinco abas |
| `lib/componentes/` | Peças repetidas: cartões, botões, mascote, xadrez, painel de plataformas |
| `lib/dados/` | Modelos, regra do nível, estado do app, leitura das contas e os dados de exemplo |
| `lib/tema/` | Cores, letras e medidas do design |
| `lib/rotas.dart` | Endereço de cada tela |
| `assets/` | Capas, ícones, logos, mascote e a fonte |

Os dados entram no app por `Repositorio` (`lib/dados/repositorio.dart`), que tem
duas versões: `steam.dart`, para contas de verdade, e `exemplo.dart`. A leitura
passa pelo servidor porque a chave da Steam não pode vir dentro do aplicativo nem
entrar neste repositório. O app guarda só a sessão que o servidor entrega, no
armazenamento seguro do celular.

## Avisos

Não há servidor mandando notificação. O próprio celular lê a conta quando o app abre
e, com ele fechado, a cada 3 horas mais ou menos (`ronda`, em `lib/main.dart`). Ele
compara com a leitura anterior e avisa do que mudou. O Android escolhe a hora exata e
pode atrasar para poupar bateria. Alguns celulares param essas rondas se a economia
de bateria estiver ligada para o app.

- **Conquista:** as que chegaram depois da última já vista, nos últimos cinco jogos
  abertos de cada conta. As que a pessoa já tinha ao ligar uma conta não contam.
- **Nível:** só quando passa do maior nível já avisado.
- **Promoção:** quando o jogo entra em promoção ou fica ainda mais barato. Na primeira
  leitura da conta, as que já estão valendo vêm juntas em um aviso só.

As regras ficam em `lib/dados/novidades.dart`. O texto aparece também com a tela
bloqueada, então nada de dados pessoais nele.

## Regra do nível

- Ultra rara vale 150 pontos, rara 60, incomum 25 e comum 10.
- Ir do nível N ao N+1 custa 36 × N pontos até o nível 30. Depois, custa
  1.080 + 2 × (N − 30).
- O rank muda a cada 20 níveis, de Filhote até Lenda, que começa no 140.
- A mesma conquista em duas plataformas conta uma vez só.
- Cada jogo soma no máximo 3.000 pontos, para ninguém subir só com jogos de
  conquista fácil. Completar um jogo comum costuma dar menos que isso.
- Jogos adicionados à mão não contam.

## Casos encerrados

O carimbo de 100% é de quem fez todas as conquistas do jogo. No PlayStation, a platina
já basta: ela pede tudo do jogo original, e a Sony soma os troféus de DLC no mesmo total.

## Créditos

- Fonte [Gabarito](https://github.com/naipefoundry/gabarito), licença OFL
  (`assets/fontes/OFL.txt`).
- Logos das lojas: [Simple Icons](https://simpleicons.org) 11.0.0. As marcas
  pertencem aos donos.
