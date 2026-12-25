# Servidor do Raccoon Games

Fica entre o app e a Steam, porque a chave da Steam não pode ir dentro do
aplicativo. Também guarda quem usa o app, as amizades e uma cópia do que cada um
fez nele. Roda no [Cloudflare Workers](https://developers.cloudflare.com/workers/).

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
| `PUT /perfil` | Recebe `{ publico }` |
| `DELETE /perfil` | Apaga tudo o que é da pessoa e desconecta todos os celulares dela |
| `DELETE /sessao` | Encerra só a sessão que fez o pedido |
| `GET /guardado` | Devolve em `{ dados }` a cópia do que a pessoa fez no app |
| `PUT /guardado` | Troca essa cópia inteira pelo que vier no corpo |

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

## O que fica guardado

O banco é um [Durable Object](https://developers.cloudflare.com/durable-objects/)
com SQLite, em `src/pessoas.ts`. Ele nasce sozinho na publicação e não precisa de
nada no painel.

- **Pessoas**: número da conta Steam, nome, foto, pontos, quantas conquistas e
  quantos jogos completos. São salvos quando o app pede `/biblioteca?perfil=1`.
- **Amizades** e pedidos.
- **Guardados**: os jogos adicionados à mão e as reviews, como o app mandou.
- **Bloqueios**: quem bloqueou quem.
- **Sessões encerradas**, até o dia em que venceriam sozinhas.

`DELETE /perfil` apaga tudo isso. De quem apagou a conta sobra só uma marca, feita
com o `SEGREDO_DA_SESSAO`, que não diz qual era a conta. Ela fica por 180 dias para
recusar as sessões antigas e, se alguém tinha bloqueado a pessoa, enquanto o
bloqueio existir, para ela não escapar dele entrando de novo.

Todo mundo que entrou vê nome, foto, pontos, conquistas e jogos completos dos
outros. A lista de jogos só aparece para amigos ou se a pessoa deixar o perfil
público, e é lida da Steam na hora. O número da conta Steam não sai para ninguém:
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

## Rodar e testar

Precisa do Node 22.18 ou mais novo.

```sh
npm ci
npm test        # testes, com a Steam fingida
npm run tipos   # confere os tipos
npm run dev     # servidor local, lendo os segredos de .dev.vars
```

## Segredos

Nenhum dos dois entra neste repositório, que é público.

| Nome | O que é |
| --- | --- |
| `CHAVE_STEAM` | Chave criada em <https://steamcommunity.com/dev/apikey> |
| `SEGREDO_DA_SESSAO` | Texto aleatório de 32 letras ou mais, que assina as sessões. Trocá-lo desconecta todo mundo e solta os bloqueios de quem apagou a conta |

## Publicar

No painel da Cloudflare, em **Workers & Pages > Create application > GitHub**,
escolha este repositório, use o nome `raccoon-games` e a pasta raiz `servidor`.
Depois da primeira publicação, crie os dois segredos em **Settings > Variables
and Secrets**. Daí em diante, cada mudança na `main` publica sozinha. As outras
branches não ganham endereço público, porque ele usaria os segredos de produção.

Sem os segredos, o servidor responde erro 500 a tudo e diz qual deles falta.

## Limites

- A Steam permite 100 mil consultas por dia. Abrir a biblioteca gasta 14 em uma
  conta de até 200 jogos, mais 2 a cada 200 jogos.
- O plano grátis da Cloudflare dá 10 ms de processamento por pedido. Uma conta de
  152 jogos gastou uns 5 ms no computador de teste, então contas bem maiores
  podem precisar do plano pago.
- A consulta que traz as conquistas de muitos jogos de uma vez não é documentada
  pela Steam. A saída, se ela sumir, está anotada em `src/steam.ts`.
