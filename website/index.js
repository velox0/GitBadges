import Fastify from 'fastify';
import serve from '@fastify/static';
import { fileURLToPath } from 'node:url';

export function createServer() {
  const app = Fastify();
  app.register(serve, { root: fileURLToPath(new URL('./public/', import.meta.url)) });
  app.setNotFoundHandler((req, reply) => reply.code(404).sendFile('404.html'));
  return app;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const address = await createServer().listen({ host: '127.0.0.1', port: Number(process.env.PORT ?? 4173) });
  console.log('GitBadges preview at', address);
}
