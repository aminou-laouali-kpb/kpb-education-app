import {
  Catch,
  HttpStatus,
  Injectable,
  NotFoundException,
  type ArgumentsHost,
  type CanActivate,
  type ExceptionFilter,
} from '@nestjs/common';
import type { Response } from 'express';

/**
 * Le drapeau des cours côté API : `KPB_COURSES_ENABLED`, FERMÉ par défaut
 * (seule la valeur `true`, casse et espaces tolérés, l'ouvre) — la même
 * variable que `features.courses` de `/config/app`.
 *
 * Coupé : les routes ÉLÈVE `/content/courses*` répondent
 * `404 { disabled: true, code: "courses_disabled" }`, AVANT l'authentification.
 * Les routes admin `/admin/courses*` et l'entrée n8n ne passent pas par ce
 * garde : l'équipe prépare les cours et les accès avant d'ouvrir.
 */
export function isCoursesEnabled(): boolean {
  return process.env.KPB_COURSES_ENABLED?.trim().toLowerCase() === 'true';
}

export class CoursesDisabledException extends NotFoundException {
  constructor() {
    super({ message: 'Courses are disabled.', code: 'courses_disabled' });
  }
}

@Injectable()
export class CoursesEnabledGuard implements CanActivate {
  canActivate(): boolean {
    if (!isCoursesEnabled()) throw new CoursesDisabledException();
    return true;
  }
}

@Catch(CoursesDisabledException)
export class CoursesDisabledFilter implements ExceptionFilter {
  catch(_exception: CoursesDisabledException, host: ArgumentsHost): void {
    host
      .switchToHttp()
      .getResponse<Response>()
      .status(HttpStatus.NOT_FOUND)
      .json({
        statusCode: HttpStatus.NOT_FOUND,
        disabled: true,
        code: 'courses_disabled',
        message: 'Courses are disabled.',
      });
  }
}
