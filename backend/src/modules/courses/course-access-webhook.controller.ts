import { createHash, timingSafeEqual } from 'node:crypto';

import {
  Body,
  Controller,
  Headers,
  HttpCode,
  NotFoundException,
  Post,
  UnauthorizedException,
} from '@nestjs/common';

import { CoursesService } from './courses.service';
import { CourseAccessWebhookDto } from './dto/course-admin.dto';

/** Longueur minimale du secret : en dessous, l'entrée reste fermée. */
export const COURSE_ACCESS_WEBHOOK_MIN_SECRET_LENGTH = 32;

/**
 * Le secret partagé avec n8n (`KPB_COURSE_ACCESS_WEBHOOK_SECRET`), ou `null`
 * si l'entrée est fermée : variable absente, vide ou trop courte.
 */
export function courseAccessWebhookSecret(): string | null {
  const secret = process.env.KPB_COURSE_ACCESS_WEBHOOK_SECRET?.trim() ?? '';
  return secret.length >= COURSE_ACCESS_WEBHOOK_MIN_SECRET_LENGTH ? secret : null;
}

/** Comparaison à temps constant (les empreintes ont toujours la même taille). */
export function secretsMatch(given: string, expected: string): boolean {
  const a = createHash('sha256').update(given, 'utf8').digest();
  const b = createHash('sha256').update(expected, 'utf8').digest();
  return timingSafeEqual(a, b);
}

/**
 * Entrée n8n : un formulaire (Google Form) appelle n8n, qui appelle cette
 * route pour ouvrir ou retirer des cours réservés à une adresse e-mail.
 *
 * - Fermée (404) tant que le secret n'est pas configuré sur le serveur.
 * - Le secret voyage dans l'en-tête `x-kpb-webhook-secret`, jamais dans l'URL.
 * - Limitée comme toute écriture (60 par minute et par adresse IP).
 * - Elle ne lit rien d'autre : la réponse dit seulement, cours par cours, si
 *   l'accès est ouvert, en attente (pas encore de compte) ou retiré.
 */
@Controller('integrations/course-access')
export class CourseAccessWebhookController {
  constructor(private readonly coursesService: CoursesService) {}

  @Post()
  @HttpCode(200)
  apply(
    @Headers('x-kpb-webhook-secret') given: string | undefined,
    @Body() input: CourseAccessWebhookDto,
  ) {
    const expected = courseAccessWebhookSecret();
    if (!expected) throw new NotFoundException();
    if (!given || !secretsMatch(given, expected)) {
      throw new UnauthorizedException('Invalid webhook secret.');
    }
    return this.coursesService.applyAccessWebhook(input, 'webhook:n8n');
  }
}
