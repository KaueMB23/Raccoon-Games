# Servidor do Raccoon Games

Fica entre o app e as lojas, porque a chave da Steam e o segredo da Microsoft não
podem ir dentro do aplicativo. Também guarda quem usa o app, as amizades, as reviews e uma cópia do
que cada um fez no app. Roda no [Cloudflare Workers](https://developers.cloudflare.com/workers/).

A conta no app é a da Steam, e as do Xbox e do PlayStation são ligadas a ela. As
senhas nunca passam por aqui, só pelas páginas da Steam e da Microsoft. O registro de cada pedido na Cloudflare, que levaria o IP e a conta Steam,
fica desligado em `wrangler.jsonc`; só os erros são registrados.

## O que ele responde

| Endereço | O que faz |
| --- | --- |
| `GET /steam/entrar?desafio=` | Abre a página de login da Steam |
| `GET /steam/volta` | A Steam devolve a pessoa aqui, e ele reabre o app com um código |
| `POST /steam/sessao` | Troca `{ codigo, segredo }` por `{ sessao }`, que vale 180 dias |
| `GET /xbox/entrar?desafio=` | Abre a página de login da Microsoft |
| `GET /xbox/volta` | A Microsoft devolve a pessoa aqui, e ele reabre o app com um código |
| `PUT /xbox` | Liga o Xbox à conta com `{ codigo, segredo }` e devolve `{ gamertag }` |
| `DELETE /xbox` | Desliga o Xbox e apaga tudo o que veio dele |
| `GET /xbox/{id}` | O mesmo que `/jogos/{id}`, para um jogo do Xbox |
| `PUT /playstation` | Liga o PlayStation à conta com `{ nome }`, o ID online, e devolve `{ ligada, nome, codigo }` |
| `DELETE /playstation` | Desliga o PlayStation e apaga tudo o que veio dele |
| `GET /playstation/{id}` | O mesmo que `/jogos/{id}`, para um jogo do PlayStation, mas sem a descrição |
| `GET /playstation/situacao` | Só com a chave de quem cuida do servidor: como está a conta da PSN que é do app |
| `GET /biblioteca` | Perfil, jogos, conquistas ganhas com raridade, pontos do nível e as próximas caçadas. Em `xbox` e `playstation` vem o mesmo dessas contas, ou nulo se não estão ligadas |
| `GET /desejos` | Lista de desejos com preço em reais (centavos) e link da loja |
| `GET /jogos/{id}` | Descrição do jogo, conquistas ganhas e as que faltam |
| `GET /pessoas?nome=` | Até 20 pessoas com esse pedaço no nome, sem ligar para acentos |
| `GET /pessoas/{id}` | O perfil de uma pessoa |
| `GET /pessoas/{id}/jogos` | Os jogos dela, com o progresso em cada um. Os das outras contas vêm em `xbox` e `playstation` |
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

Tudo depois de `/xbox/volta` pede o cabeçalho `Authorization: Bearer {sessao}`, e
é dele que sai quem está pedindo. Erros vêm como `{ erro, mensagem }`. Os que o app
precisa tratar são `sem_login`, `perfil_privado`, `steam_fora_do_ar` e
`muitos_pedidos`. O Xbox ou o PlayStation fora do ar não dá erro em `/biblioteca`:
vem a última leitura.

A lista de desejos vem vazia também quando o perfil é privado: a Steam não avisa
a diferença.

## Xbox

Os campos de `xbox` ficam separados dos da Steam porque as versões até a 0.5.1 só
conhecem os da Steam. Um jogo que está nas duas contas traz em `steam` o número dele
lá. Os dois são o mesmo se o nome for igual sem contar acentos, símbolos e
maiúsculas. Neles, a conquista com o mesmo nome vale pontos uma vez só, na Steam, e
o limite de 3.000 pontos é um para os dois.

Cada leitura só pede ao Xbox as conquistas dos jogos que mudaram desde a última. Na
primeira, uma conta muito grande pode não caber nos pedidos que a Cloudflare deixa
fazer. O que faltou vem nas leituras seguintes, e `faltaLer` diz quantos jogos são.

`vencida` quer dizer que a Microsoft não aceita mais o acesso, e a pessoa precisa
entrar de novo. Acontece se ela tirar a permissão ou ficar uns três meses sem abrir
o app.

## PlayStation

A Sony não oferece leitura oficial, e os termos dela proíbem robôs. Por isso a
leitura usa uma conta da PSN que é só do app, que pode ser banida, e só enxerga
quem deixa o histórico de jogos visível para qualquer pessoa. O código `npsso` de um
usuário nunca deve ser pedido: ele vale como a senha.

Como a pessoa não entra na conta dela, precisa provar que é a dona. `PUT
/playstation` devolve um `codigo` para ela escrever no "Sobre mim" do perfil da PSN, e
o mesmo pedido, feito de novo, encontra o código lá e responde `ligada`. Depois ela
pode apagá-lo. O código sai sempre igual e só serve para aquela pessoa e aquela conta.

Em `jogos`, `steam` é o número do mesmo jogo na Steam da pessoa, e `xbox`, o do Xbox
se ela não o tem na Steam. Vale a regra do Xbox: conquista repetida conta na Steam,
depois no Xbox e só então no PlayStation.

Todo mundo divide o limite de consultas de uma conta só, e cada jogo gasta 2. Os
jogos entram em uma fila e são lidos em lotes de 20, a começar pelos últimos que a
pessoa jogou, mesmo com o app fechado. `faltaLer` diz quantos faltam. Uma conta de 300
jogos leva cerca de meia hora na primeira vez. Depois, só os que mudaram são relidos.

Com `platina`, o jogo conta como completo mesmo faltando troféus. Ela pede tudo do jogo
original, e a Sony soma em `total` os troféus de DLC e de outros conteúdos que chegaram
depois. Um jogo sem platina só fica completo com todos.

`fechada` quer dizer que a pessoa fechou o histórico de jogos, e `parada`, que a conta
do app não consegue mais entrar. Nos dois casos os jogos já lidos continuam.

A conta do app fica em `src/conta_da_sony.ts`. Ela entra com o `CODIGO_DA_PSN` e, durante
o dia, renova o acesso. Renovar não adia o prazo que a Sony dá, de uns 10 dias, então uma
vez por dia ela entra de novo com o código. Se ele for recusado, a renovação ainda serve
até o prazo acabar, e é esse o tempo para criar outro código e trocar o segredo.
`GET /playstation/situacao` mostra quantos dias faltam, se o código ainda vale e o último
problema. A chave dele fica fora do repositório, que só tem o resumo dela em
`src/index.ts`.

## Reviews

O app não publica uma review por vez: ele manda a cópia inteira, e o servidor põe
no ar as que mudaram e tira as que sumiram. Do que veio do celular só valem nota,
texto, spoiler, jogo e plataforma. Conquistas, horas e capa são lidas da Steam na
hora de publicar, ou da última leitura do Xbox e do PlayStation, e ficam vazias se a loja não
confirmar ou se o jogo foi adicionado à mão. Se a Steam não responder, `publicado` volta falso e o app manda de novo na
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
  quantos jogos completos ou platinados. São salvos quando o app pede `/biblioteca?perfil=1`.
- **Amizades** e pedidos.
- **Guardados**: os jogos adicionados à mão e as reviews, como o app mandou.
- **Reviews** que todo mundo vê, quem achou cada uma útil e quem a denunciou.
- **Bloqueios**: quem bloqueou quem.
- **Sessões encerradas**, até o dia em que venceriam sozinhas.

Quem liga o Xbox tem um Durable Object só seu, em `src/conta_xbox.ts`, com o número
e o nome da conta do Xbox, os jogos, as conquistas e a renovação do acesso, trancada
com o `SEGREDO_DA_SESSAO`. O nome no Xbox só aparece para a própria pessoa. Desligar
o Xbox apaga tudo dali. A permissão dada ao app continua listada na conta Microsoft
até a pessoa tirá-la, mas o servidor já não tem como usá-la.

Quem liga o PlayStation também tem um só seu, em `src/conta_playstation.ts`, com o
número da conta, o ID online, os jogos e os troféus. O ID online só aparece para a
própria pessoa, e desligar apaga tudo dali. O de `src/conta_da_sony.ts` guarda o acesso
da conta do app, trancado com o `SEGREDO_DA_SESSAO`.

`DELETE /perfil` apaga tudo isso, menos a conta do app. De quem apagou a conta sobra só uma marca, feita
com o `SEGREDO_DA_SESSAO`, que não diz qual era a conta. Ela fica por 180 dias para
recusar as sessões antigas e, se alguém tinha bloqueado a pessoa, enquanto o
bloqueio existir, para ela não escapar dele entrando de novo.

Todo mundo que entrou vê nome, foto, pontos, conquistas, jogos completos e
reviews dos outros. A lista de jogos só aparece para amigos ou se a pessoa deixar
o perfil público, e é lida da Steam na hora. O número da conta Steam não sai para ninguém:
cada pessoa tem um `id` sorteado.

Para mudar as tabelas, lembre que elas já existem com dados: `CREATE TABLE IF NOT
EXISTS` não altera a que já está lá.

## Login no app

1. Sorteie um `segredo` e calcule o `desafio`: SHA-256 dele em base64url, sem `=`.
2. Abra `/steam/entrar?desafio=...` no navegador do celular.
3. O app reabre em `com.raccoongames.app://steam?codigo=...` ou `?erro=login_recusado`.
4. Mande o `codigo` e o `segredo` para `/steam/sessao` em até 2 minutos.
5. Guarde a `sessao` no armazenamento seguro do celular. Para desligar a conta,
   chame `DELETE /sessao` e apague-a.

O do Xbox é igual, com `/xbox/entrar`, a volta em `com.raccoongames.app://xbox` e o
`codigo` e o `segredo` em `PUT /xbox`, já com a sessão da Steam. Se o servidor não
tiver os segredos do Xbox, o app reabre com `?erro=xbox_desligado`.

## Rodar e testar

Precisa do Node 22.18 ou mais novo.

```sh
npm ci
npm test        # testes, com as lojas fingidas
npm run tipos   # confere os tipos
npm run dev     # servidor local, lendo os segredos de .dev.vars
```

## Segredos

Nenhum deles entra neste repositório, que é público.

| Nome | O que é |
| --- | --- |
| `CHAVE_STEAM` | Chave criada em <https://steamcommunity.com/dev/apikey> |
| `SEGREDO_DA_SESSAO` | Texto aleatório de 32 letras ou mais, que assina as sessões. Trocá-lo desconecta todo mundo, também do Xbox, muda os códigos do PlayStation e solta os bloqueios de quem apagou a conta |
| `CONTA_DO_CRIADOR` | Opcional. Número da conta Steam (17 dígitos) de quem criou o app, a única que pode destacar a própria review e que cuida das denúncias. Crie como segredo: uma variável comum some na publicação seguinte |
| `APP_DO_XBOX` | Opcional. Application (client) ID do cadastro na Microsoft. Também como segredo |
| `SEGREDO_DO_XBOX` | Opcional. O valor (Value) do segredo criado nesse cadastro. Vence em no máximo dois anos: anote a data e troque antes |
| `CODIGO_DA_PSN` | Opcional. Código `npsso` da conta da PSN que é só do app. Sem ele, ninguém liga o PlayStation. Ele também vence, e o servidor o testa uma vez por dia: ver PlayStation, acima |

O cadastro na Microsoft é feito em <https://entra.microsoft.com>, em **App
registrations > New registration**, só para contas pessoais (*Personal accounts
only*), com um endereço de volta do tipo **Web** igual a
`https://endereco-do-servidor/xbox/volta`. O segredo fica em **Certificates &
secrets**. Sem os dois, o resto do app funciona e o botão do Xbox avisa que a ligação
ainda não está pronta.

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
- O Xbox é lido com até 48 pedidos por vez, porque a Cloudflare grátis para em 50. A
  Microsoft só documenta o login e as conquistas dos jogos do Xbox One em diante. A
  lista de jogos, o tempo de jogo e o Xbox 360 usam o que o app dela usa, e podem
  mudar sem aviso. Os termos dela só deixam usar esses dados sem fins comerciais.
- A Sony aceita umas 300 consultas a cada 15 minutos da conta do app, segundo quem
  mantém a [psn-api](https://github.com/achievements-app/psn-api). O servidor para em
  280 e deixa 60 para quem está com o app aberto. Ligar uma conta de 300 jogos ocupa
  a fila de todo mundo por meia hora.
- A consulta que traz as conquistas de muitos jogos de uma vez não é documentada
  pela Steam. A saída, se ela sumir, está anotada em `src/steam.ts`.
