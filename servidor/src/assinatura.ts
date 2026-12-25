/**
 * Textos assinados pelo servidor, para ele reconhecer depois sem guardar nada.
 *
 * O [uso] entra na assinatura: um código de login não serve como sessão.
 */
type Uso = 'codigo' | 'sessao';

const texto = new TextEncoder();

const paraBase64Url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes))
    .replaceAll('+', '-')
    .replaceAll('/', '_')
    .replaceAll('=', '');

const deBase64Url = (s: string) =>
  Uint8Array.from(atob(s.replaceAll('-', '+').replaceAll('_', '/')), (c) => c.charCodeAt(0));

const chaveDe = (segredo: string) =>
  crypto.subtle.importKey('raw', texto.encode(segredo), { name: 'HMAC', hash: 'SHA-256' }, false, [
    'sign',
    'verify',
  ]);

export async function assinar(
  segredo: string,
  uso: Uso,
  dados: Record<string, string>,
  segundos: number,
): Promise<string> {
  const vence = Math.floor(Date.now() / 1000) + segundos;
  const corpo = paraBase64Url(texto.encode(JSON.stringify({ ...dados, vence })));
  const assinatura = await crypto.subtle.sign(
    'HMAC',
    await chaveDe(segredo),
    texto.encode(`${uso}.${corpo}`),
  );
  return `${corpo}.${paraBase64Url(new Uint8Array(assinatura))}`;
}

/** Devolve os dados assinados, ou nulo se o texto for falso ou tiver vencido. */
export async function conferir(
  segredo: string,
  uso: Uso,
  assinado: string,
): Promise<Record<string, string> | null> {
  const [corpo, assinatura, sobra] = assinado.split('.');
  if (!corpo || !assinatura || sobra !== undefined) return null;
  try {
    const valida = await crypto.subtle.verify(
      'HMAC',
      await chaveDe(segredo),
      deBase64Url(assinatura),
      texto.encode(`${uso}.${corpo}`),
    );
    if (!valida) return null;
    const { vence, ...dados } = JSON.parse(new TextDecoder().decode(deBase64Url(corpo)));
    return vence > Date.now() / 1000 ? dados : null;
  } catch {
    return null; // Base64 inválido.
  }
}

/**
 * Um nome para `conta` que não diz qual ela é, mas sai sempre igual. Serve para
 * lembrar de quem já apagou a conta sem guardar o número dela.
 */
export async function marcaDe(segredo: string, conta: string): Promise<string> {
  const marca = await crypto.subtle.sign('HMAC', await chaveDe(segredo), texto.encode(`marca.${conta}`));
  return paraBase64Url(new Uint8Array(marca));
}

const cofreDe = async (segredo: string) =>
  crypto.subtle.importKey(
    'raw',
    await crypto.subtle.digest('SHA-256', texto.encode(`cofre.${segredo}`)),
    'AES-GCM',
    false,
    ['encrypt', 'decrypt'],
  );

/** Esconde um texto que só o servidor pode ler de volta. */
export async function trancar(segredo: string, aberto: string): Promise<string> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const trancado = await crypto.subtle.encrypt(
    { name: 'AES-GCM', iv },
    await cofreDe(segredo),
    texto.encode(aberto),
  );
  return `${paraBase64Url(iv)}.${paraBase64Url(new Uint8Array(trancado))}`;
}

/** Nulo se o segredo do servidor mudou depois de [trancar]. */
export async function destrancar(segredo: string, trancado: string): Promise<string | null> {
  const [iv = '', corpo = ''] = trancado.split('.');
  try {
    const aberto = await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv: deBase64Url(iv) },
      await cofreDe(segredo),
      deBase64Url(corpo),
    );
    return new TextDecoder().decode(aberto);
  } catch {
    return null;
  }
}

/** SHA-256 em base64url, como no PKCE. */
export async function resumo(segredo: string): Promise<string> {
  return paraBase64Url(new Uint8Array(await crypto.subtle.digest('SHA-256', texto.encode(segredo))));
}
