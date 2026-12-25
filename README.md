# Raccoon Games

App Android que junta seus jogos de Steam, Xbox, PlayStation e Epic em um lugar
só: lista de jogos, lista de desejos com link para a loja, reviews e um nível
único somando as conquistas.

Na primeira versão, Steam e Xbox são contas ligadas de verdade. Jogos de
PlayStation e Epic são adicionados à mão e não dão pontos de nível.

> **Versão de teste.** Jogos, preços, pontos e reviews são exemplos inventados.
> A ligação real com as contas ainda não existe.

## Rodar

Precisa do [Flutter](https://docs.flutter.dev/get-started/install) 3.50 ou mais
novo e do Android SDK.

```sh
flutter pub get
flutter run                  # no celular ou emulador conectado
flutter test                 # testes
flutter build apk --release  # gera build/app/outputs/flutter-apk/app-release.apk
```

O APK sai assinado com uma chave de teste. Antes de publicar na Play Store é
preciso criar a chave definitiva, que não pode entrar neste repositório.

## Onde fica cada coisa

| Pasta | O que tem |
| --- | --- |
| `lib/telas/` | Uma tela por arquivo. `moldura_das_abas.dart` é a barra com as cinco abas |
| `lib/componentes/` | Peças repetidas: cartões, botões, mascote, xadrez, painel de plataformas |
| `lib/dados/` | Modelos, regra do nível, estado do app e os dados de exemplo |
| `lib/tema/` | Cores, letras e medidas do design |
| `lib/rotas.dart` | Endereço de cada tela |
| `assets/` | Capas, ícones, logos, mascote e a fonte |

Para trocar os exemplos por dados reais, crie outra implementação de
`Repositorio` (`lib/dados/repositorio.dart`) e use-a em `lib/main.dart`. As telas
não mudam. A leitura das contas precisa passar por um servidor: a chave da Steam
não pode vir dentro do aplicativo nem entrar neste repositório.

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
