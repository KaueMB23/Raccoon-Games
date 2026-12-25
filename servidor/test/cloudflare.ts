/** Finge o módulo que só existe dentro da Cloudflare. Carregado antes dos testes. */
import { registerHooks } from 'node:module';

const modulo = `export class DurableObject {
  constructor(ctx, env) { this.ctx = ctx; this.env = env; }
}`;

registerHooks({
  resolve: (nome, contexto, seguir) =>
    nome === 'cloudflare:workers'
      ? { url: `data:text/javascript,${encodeURIComponent(modulo)}`, shortCircuit: true }
      : seguir(nome, contexto),
});
