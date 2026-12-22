import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import type { Request, Response } from 'express';
import { Observable, tap } from 'rxjs';

import { CATALOG_SOURCE_DATABASE } from './catalog-degraded-mode';

/**
 * Autorise un cache placé devant l'API (CDN) à garder le catalogue public.
 *
 * Les coupures constatées sont des coupures de réseau vers l'hébergeur : le
 * serveur va bien, personne ne l'atteint. `stale-if-error` laisse alors le CDN
 * servir la dernière copie pendant une journée au lieu d'une erreur. Sans CDN,
 * cet en-tête ne change rien : l'app ne met pas ces réponses en cache HTTP.
 *
 * Fraîcheur : une correction du catalogue est visible au plus 10 min après.
 *
 * Pas de `s-maxage` : il vaut `proxy-revalidate`, et Cloudflare ignore alors
 * `stale-if-error`, c'est-à-dire le secours lui-même.
 */
export const PUBLIC_CATALOG_CACHE_CONTROL =
  'public, max-age=300, stale-while-revalidate=300, stale-if-error=86400';

@Injectable()
export class PublicCatalogCacheInterceptor implements NestInterceptor {
  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const http = context.switchToHttp();
    const request = http.getRequest<Request>();
    const response = http.getResponse<Response>();
    return next.handle().pipe(
      // Après le succès seulement : un décorateur `@Header` poserait aussi
      // l'en-tête sur un 503, et le CDN garderait la panne.
      tap((body: unknown) => {
        // Un navigateur (l'administration) envoie `Origin` et reçoit des
        // en-têtes CORS à son nom : cette copie-là n'est pas partageable, et
        // l'équipe doit voir sa correction tout de suite. Les données de
        // démonstration du mode dégradé ne se gardent pas non plus.
        const shareable =
          !request.headers.origin &&
          (body as { source?: string } | null)?.source ===
            CATALOG_SOURCE_DATABASE;
        response.setHeader(
          'Cache-Control',
          shareable ? PUBLIC_CATALOG_CACHE_CONTROL : 'private, no-store',
        );
      }),
    );
  }
}
