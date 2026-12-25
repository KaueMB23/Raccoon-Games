# Servidor do Raccoon Games

Fica entre o app e a Steam. Existe porque a chave da Steam não pode ir dentro do
aplicativo. Roda no [Cloudflare Workers](https://developers.cloudflare.com/workers/).

Ele não tem banco de dados: lê a Steam na hora, responde ao app e não guarda
nada da pessoa. A senha dela nunca passa por aqui, só pela página da Steam. O
registro de cada pedido na Cloudflare, que levaria o IP e a conta Steam, fica
desligado em `wrangler.jsonc`; só os erros são registrados.

## O que ele responde

| Endereço | O que faz |
| --- | --- |
| `GET /steam/entrar?desafio=` | Abre a página de login da Steam |
| `GET /steam/volta` | A Steam devolve a pessoa aqui, e ele reabre o app com um código |
| `POST /steam/sessao` | Troca `{ codigo, segredo }` por `{ sessao }`, que vale 180 dias |
| `GET /biblioteca` | Perfil, jogos, conquistas ganhas com raridade, pontos do nível e as próximas caçadas |
| `GET /desejos` | Lista de desejos com preço em reais (centavos) e link da loja |
| `GET /jogos/{id}` | Descrição do jogo, conquistas ganhas e as que faltam |

Cada jogo soma no máximo 3.000 pontos. O que passar disso fica fora de `pontos` e
vem em `pontosAcimaDoLimite`. Em `cacadas`, para os últimos jogos abertos, vêm até
três conquistas que mais compensam tentar: as que valem mais pontos entre as que
bastante gente já ganhou.

Os três últimos pedem o cabeçalho `Authorization: Bearer {sessao}` e só mostram a
conta de quem entrou. Erros vêm como `{ erro, mensagem }`. Os que o app precisa
tratar são `sem_login`, `perfil_privado`, `steam_fora_do_ar` e `muitos_pedidos`.

A lista de desejos vem vazia também quando o perfil é privado: a Steam não avisa
a diferença.

## Login no app

1. Sorteie um `segredo` e calcule o `desafio`: SHA-256 dele em base64url, sem `=`.
2. Abra `/steam/entrar?desafio=...` no navegador do celular.
3. O app reabre em `com.raccoongames.app://steam?codigo=...` ou `?erro=login_recusado`.
4. Mande o `codigo` e o `segredo` para `/steam/sessao` em até 2 minutos.
5. Guarde a `sessao` no armazenamento seguro do celular. Para desligar a conta,
   apague-a.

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
| `SEGREDO_DA_SESSAO` | Texto aleatório de 32 letras ou mais, que assina as sessões. Trocá-lo desconecta todo mundo |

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
