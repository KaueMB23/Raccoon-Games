# Servidor do Raccoon Games

Fica entre o app e a Steam, porque a chave da Steam não pode ir dentro do
aplicativo. Também guarda quem usa o app, as amizades, as reviews e uma cópia do
que cada um fez no app. Roda no [Cloudflare Workers](https://developers.cloudflare.com/workers/).

A conta no app é a da Steam. A senha dela nunca passa por aqui, só pela página da
Steam. O registro de cada pedido na Cloudflare, que levaria o IP e a conta Steam,
fica desligado em `wrangler.jsonc`; só os erros são registrados.

## O que ele responde

| Endereço | O que faz |
| --- | --- |
| `GET /steam/entrar?desafio=` | Abre a página de login da Steam |
| `GET /steam/volta` | A Steam devolve a pessoa aqui, e ele reabre o app com um código |
| `POST /steam/sessao` | Troca `{ codigo, segredo }` por `{ sessao }`, que vale 180 dias |
| `GET /biblioteca` | Perfil, jogos, conquistas ganhas com raridade, pontos do nível e as próximas caçadas |
| `GET /desejos` | Lista de desejos com preço em reais (centavos) e link da loja |
| `GET /jogos/{id}` | Descrição do jogo, conquistas ganhas e as que faltam |
| `GET /pessoas?nome=` | Até 20 pessoas com esse pedaço no nome, sem ligar para acentos |
| `GET /pessoas/{id}` | O perfil de uma pessoa |
| `GET /pessoas/{id}/jogos` | Os jogos dela, com o progresso em cada um |
| `GET /amigos` | Amigos, pedidos recebidos e enviados, quem a pessoa bloqueou e se o próprio perfil é público |
| `PUT /amigos/{id}` | Pede amizade, até 50 sem resposta. Se a outra pessoa já tinha pedido, aceita |
| `DELETE /amigos/{id}` | Desfaz a amizade, recusa o pedido ou cancela o que enviou |
| `PUT /bloqueados/{id}` | Bloqueia: desfaz a amizade, e um não acha mais o outro |
| `DELETE /bloqueados/{id}` | Desbloqueia |
| `GET /reviews?jogo=&pular=` | 30 reviews dos outros por vez: a do criador do app primeiro e depois as mais novas. Com `jogo`, só as dele, com a média e quantas são |
| `PUT /reviews/{id}/util` | Marca a review de outra pessoa como útil |
| `DELETE /reviews/{id}/util` | Desmarca |
| `PUT /reviews/{id}/denuncia` | Denuncia a review de outra pessoa, com `{ "motivo": "ofensa" }`, `propaganda`, `spoiler` ou `outro`, e a esconde de quem denunciou |
| `GET /denuncias` | Só para quem criou o app: as reviews denunciadas que falta olhar e depois as que já saíram do ar, 50 no máximo |
| `PUT /denuncias/{id}` | Só para quem criou o app: tira a review do ar com `{ "tirar": true }`, ou a deixa ou põe de volta com `false` |
| `PUT /perfil` | Recebe `{ publico }` |
| `DELETE /perfil` | Apaga tudo o que é da pessoa e desconecta todos os celulares dela |
| `DELETE /sessao` | Encerra só a sessão que fez o pedido |
| `GET /guardado` | Devolve em `{ dados, publicado, foraDoAr }` a cópia do que a pessoa fez no app, se as reviews de lá já estão iguais para todo mundo e os jogos das que foram tiradas do ar |
| `PUT /guardado?reviews=1` | Troca essa cópia inteira pelo que vier no corpo e publica as reviews, devolvendo `{ publicado, foraDoAr }`. Sem `reviews`, só guarda |

Cada jogo soma no máximo 3.000 pontos. O que passar disso fica fora de `pontos` e
vem em `pontosAcimaDoLimite`. Em `cacadas`, para os últimos jogos abertos, vêm até
três conquistas que mais compensam tentar: as que valem mais pontos entre as que
bastante gente já ganhou.

Tudo depois de `/steam/sessao` pede o cabeçalho `Authorization: Bearer {sessao}`, e
é dele que sai quem está pedindo. Erros vêm como `{ erro, mensagem }`. Os que o app
precisa tratar são `sem_login`, `perfil_privado`, `steam_fora_do_ar` e
`muitos_pedidos`.

A lista de desejos vem vazia também quando o perfil é privado: a Steam não avisa
a diferença.

## Reviews

O app não publica uma review por vez: ele manda a cópia inteira, e o servidor põe
no ar as que mudaram e tira as que sumiram. Do que veio do celular só valem nota,
texto, spoiler, jogo e plataforma. Conquistas, horas e capa são lidas da Steam na
hora de publicar, e ficam vazias se ela não confirmar ou se o jogo foi adicionado
à mão. Se a Steam não responder, `publicado` volta falso e o app manda de novo na
próxima atualização.

Ficam de fora as reviews sem `escrita`, a data que o app põe a partir da versão
0.5.0. Antes disso o app dizia que ninguém mais as via, então é a pessoa quem
decide se as publica.

Denunciar não tira nada do ar sozinho, senão um grupo de amigos calaria qualquer
um: a review some para quem denunciou e entra na lista de quem criou o app, sem
dizer quem foi. A que ele tira do ar continua marcada mesmo se o autor a editar ou
apagar, senão bastaria escrever de novo sobre o mesmo jogo.

## O que fica guardado

O banco é um [Durable Object](https://developers.cloudflare.com/durable-objects/)
com SQLite, em `src/pessoas.ts`. Ele nasce sozinho na publicação e não precisa de
nada no painel.

- **Pessoas**: número da conta Steam, nome, foto, pontos, quantas conquistas e
  quantos jogos completos. São salvos quando o app pede `/biblioteca?perfil=1`.
- **Amizades** e pedidos.
- **Guardados**: os jogos adicionados à mão e as reviews, como o app mandou.
- **Reviews** que todo mundo vê, quem achou cada uma útil e quem a denunciou.
- **Bloqueios**: quem bloqueou quem.
- **Sessões encerradas**, até o dia em que venceriam sozinhas.

`DELETE /perfil` apaga tudo isso. De quem apagou a conta sobra só uma marca, feita
com o `SEGREDO_DA_SESSAO`, que não diz qual era a conta. Ela fica por 180 dias para
recusar as sessões antigas e, se alguém tinha bloqueado a pessoa, enquanto o
bloqueio existir, para ela não escapar dele entrando de novo.

Todo mundo que entrou vê nome, foto, pontos, conquistas, jogos completos e
reviews dos outros. A lista de jogos só aparece para amigos ou se a pessoa deixar
o perfil público, e é lida da Steam na hora. O número da conta Steam não sai para ninguém:
cada pessoa tem um `id` sorteado.

Para mudar as tabelas, lembre que elas já existem com dados: `CREATE TABLE IF NOT
EXISTS` não altera a que já está lá.

## PlayStation, em teste

`GET /playstation/teste?nome=` diz se dá para ler daqui os troféus de alguém, e em
que etapa parou se não der. O app não usa, e o endereço só responde a quem tem a
chave do teste, que fica fora do repositório.

A Sony não oferece leitura oficial, e os termos dela proíbem robôs. Por isso a
leitura usa uma conta da PSN que é só do app, que pode ser banida, e só enxerga
quem deixa os troféus visíveis para qualquer pessoa. O código de um usuário nunca
deve ser pedido: ele vale como a senha.

## Login no app

1. Sorteie um `segredo` e calcule o `desafio`: SHA-256 dele em base64url, sem `=`.
2. Abra `/steam/entrar?desafio=...` no navegador do celular.
3. O app reabre em `com.raccoongames.app://steam?codigo=...` ou `?erro=login_recusado`.
4. Mande o `codigo` e o `segredo` para `/steam/sessao` em até 2 minutos.
5. Guarde a `sessao` no armazenamento seguro do celular. Para desligar a conta,
   chame `DELETE /sessao` e apague-a.

## Rodar e testar

Precisa do Node 22.18 ou mais novo.

```sh
npm ci
npm test        # testes, com a Steam fingida
npm run tipos   # confere os tipos
npm run dev     # servidor local, lendo os segredos de .dev.vars
```

## Segredos

Nenhum deles entra neste repositório, que é público.

| Nome | O que é |
| --- | --- |
| `CHAVE_STEAM` | Chave criada em <https://steamcommunity.com/dev/apikey> |
| `SEGREDO_DA_SESSAO` | Texto aleatório de 32 letras ou mais, que assina as sessões. Trocá-lo desconecta todo mundo e solta os bloqueios de quem apagou a conta |
| `CONTA_DO_CRIADOR` | Opcional. Número da conta Steam (17 dígitos) de quem criou o app, a única que pode destacar a própria review e que cuida das denúncias. Crie como segredo: uma variável comum some na publicação seguinte |
| `CODIGO_DA_PSN` | Opcional. Código `npsso` da conta da PSN que é só do app, para o teste do PlayStation. Vence em uns 2 meses |

## Publicar

No painel da Cloudflare, em **Workers & Pages > Create application > GitHub**,
escolha este repositório, use o nome `raccoon-games` e a pasta raiz `servidor`.
Depois da primeira publicação, crie os segredos em **Settings > Variables
and Secrets**. Daí em diante, cada mudança na `main` publica sozinha. As outras
branches não ganham endereço público, porque ele usaria os segredos de produção.

Sem os dois primeiros segredos, o servidor responde erro 500 a tudo e diz qual deles falta.

## Limites

- A Steam permite 100 mil consultas por dia. Abrir a biblioteca gasta 14 em uma
  conta de até 200 jogos, mais 2 a cada 200 jogos. Publicar reviews gasta 3.
- Para os avisos, cada celular confere a conta umas 8 vezes por dia com o app
  fechado, a 16 consultas por vez: 128 por dia. As 100 mil dão para uns 780
  celulares. É o primeiro limite que o app encontra se crescer.
- O plano grátis da Cloudflare dá 10 ms de processamento por pedido. Uma conta de
  152 jogos gastou uns 5 ms no computador de teste, então contas bem maiores
  podem precisar do plano pago.
- A consulta que traz as conquistas de muitos jogos de uma vez não é documentada
  pela Steam. A saída, se ela sumir, está anotada em `src/steam.ts`.
