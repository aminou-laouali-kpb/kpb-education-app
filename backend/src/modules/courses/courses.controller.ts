import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
  Res,
  UseFilters,
  UseGuards,
} from '@nestjs/common';
import type { Response } from 'express';

import { Roles } from '../../common/decorators/roles.decorator';
import { InternalRole } from '../../common/enums/internal-role.enum';
import { AdminAuthGuard } from '../../common/guards/admin-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { StudentAuthGuard } from '../../common/guards/student-auth.guard';
import type { AdminSessionUser } from '../auth/auth.service';
import { CoursesDisabledFilter, CoursesEnabledGuard } from './courses.feature';
import { CoursesService } from './courses.service';
import {
  GrantCourseAccessDto,
  SearchStudentsQueryDto,
  UpdateCourseDto,
} from './dto/course-admin.dto';

/** `bytes=a-b`, `bytes=a-`, `bytes=-n` ; une seule plage. */
export function parseByteRange(
  header: string | undefined,
  size: number,
): { start: number; end: number } | 'invalid' | null {
  if (!header) return null;
  const match = /^bytes=(\d*)-(\d*)$/.exec(header.trim());
  if (!match || (match[1] === '' && match[2] === '')) return 'invalid';
  let start: number;
  let end: number;
  if (match[1] === '') {
    const suffix = Number(match[2]);
    if (suffix === 0) return 'invalid';
    start = Math.max(0, size - suffix);
    end = size - 1;
  } else {
    start = Number(match[1]);
    end = match[2] === '' ? size - 1 : Math.min(Number(match[2]), size - 1);
  }
  if (start > end || start >= size) return 'invalid';
  return { start, end };
}

type StudentRequest = { studentUser: { id: string } };
type AdminRequest = { adminUser?: AdminSessionUser };

// Catalogue « Cours » : connexion obligatoire pour l'élève (décision du
// 28/11/2026), y compris pour le HSK 1 gratuit. Les routes élève sont fermées
// (404 `courses_disabled`) tant que `KPB_COURSES_ENABLED` n'est pas ouvert.
@Controller()
@UseFilters(CoursesDisabledFilter)
export class CoursesController {
  constructor(private readonly coursesService: CoursesService) {}

  @Get('content/courses')
  @UseGuards(CoursesEnabledGuard, StudentAuthGuard)
  list(@Req() req: StudentRequest) {
    return this.coursesService.listForStudent(req.studentUser.id);
  }

  // Sons des quiz : adressés par leur empreinte (immuables), sans session —
  // le lecteur audio de l'app les met en cache. L'empreinte n'est connue que
  // de qui a reçu les leçons.
  @Get('content/courses/media/:id')
  @UseGuards(CoursesEnabledGuard)
  async media(
    @Param('id') id: string,
    @Req() req: { headers: Record<string, string | undefined> },
    @Res() res: Response,
  ) {
    const media = await this.coursesService.getMedia(id);
    const bytes = Buffer.from(media.bytes);
    res.setHeader('Content-Type', media.mime);
    if (media.mime === 'application/pdf') {
      res.setHeader('Content-Disposition', 'inline; filename="Guide-HSK-KPB.pdf"');
    }
    res.setHeader('Accept-Ranges', 'bytes');
    res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');
    // Le lecteur audio d'iOS (AVPlayer) exige les requêtes par plage
    // (« Range: bytes=0-1 ») : sans réponse 206, il refuse le son (erreur
    // -12939, vu en simulateur le 28/11/2026).
    const range = parseByteRange(req.headers.range, bytes.length);
    if (range === 'invalid') {
      res.status(416).setHeader('Content-Range', `bytes */${bytes.length}`);
      res.end();
      return;
    }
    if (range) {
      res.status(206);
      res.setHeader('Content-Range', `bytes ${range.start}-${range.end}/${bytes.length}`);
      res.setHeader('Content-Length', String(range.end - range.start + 1));
      res.end(bytes.subarray(range.start, range.end + 1));
      return;
    }
    res.setHeader('Content-Length', String(bytes.length));
    res.end(bytes);
  }

  @Get('content/courses/:slug')
  @UseGuards(CoursesEnabledGuard, StudentAuthGuard)
  detail(@Param('slug') slug: string, @Req() req: StudentRequest) {
    return this.coursesService.getForStudent(req.studentUser.id, slug);
  }

  @Get('admin/courses')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  adminList() {
    return this.coursesService.listAdmin();
  }

  // Déclarée AVANT `admin/courses/:id/...` : recherche d'élèves par nom,
  // prénom ou e-mail, avec leurs accès aux cours.
  @Get('admin/courses/students')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  students(@Query() query: SearchStudentsQueryDto) {
    return this.coursesService.searchStudents(query.q);
  }

  @Patch('admin/courses/:id')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  update(@Param('id') id: string, @Body() input: UpdateCourseDto) {
    return this.coursesService.updateCourse(id, input);
  }

  @Get('admin/courses/:id/accesses')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  accesses(@Param('id') id: string) {
    return this.coursesService.listAccesses(id);
  }

  @Post('admin/courses/:id/accesses')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  grant(
    @Param('id') id: string,
    @Body() input: GrantCourseAccessDto,
    @Req() req: AdminRequest,
  ) {
    return this.coursesService.grantAccess(
      id,
      input,
      req.adminUser?.email ?? 'unknown-admin',
    );
  }

  @Delete('admin/courses/pending-accesses/:pendingId')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  cancelPending(@Param('pendingId') pendingId: string) {
    return this.coursesService.cancelPendingAccess(pendingId);
  }

  @Delete('admin/courses/accesses/:accessId')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  revoke(@Param('accessId') accessId: string) {
    return this.coursesService.revokeAccess(accessId);
  }
}
