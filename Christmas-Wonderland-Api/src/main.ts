import { INestApplication, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import helmet from 'helmet';
import { AppModule } from './app.module';

type RequestHandler = (req: unknown, res: unknown) => void;

let cachedServerPromise: Promise<RequestHandler> | null = null;

async function createApp(): Promise<INestApplication> {
  const app = await NestFactory.create(AppModule, {
    logger: ['error', 'warn', 'log'],
  });

  app.use(helmet());
  app.enableCors();
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );

  return app;
}

async function getServerHandler(): Promise<RequestHandler> {
  if (!cachedServerPromise) {
    cachedServerPromise = createApp()
      .then(async (app) => {
        await app.init();
        return app.getHttpAdapter().getInstance() as RequestHandler;
      })
      .catch((err) => {
        cachedServerPromise = null;
        throw err;
      });
  }
  return cachedServerPromise;
}

/** Serverless entrypoint used by Vercel Functions (`src/main.ts`). */
export default async function handler(req: unknown, res: unknown): Promise<void> {
  const server = await getServerHandler();
  server(req, res);
}

if (!process.env.VERCEL) {
  void createApp().then(async (app) => {
    const port = process.env.PORT ?? 3000;
    await app.listen(port);
  });
}
