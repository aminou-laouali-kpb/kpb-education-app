import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Req,
  Res,
  UseGuards,
} from '@nestjs/common';
import type { Response } from 'express';

import { Roles } from '../../common/decorators/roles.decorator';
import { InternalRole } from '../../common/enums/internal-role.enum';
import { AdminAuthGuard } from '../../common/guards/admin-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { StudentAuthGuard } from '../../common/guards/student-auth.guard';
import type { AdminSessionUser } from '../auth/auth.service';
import { CoursesService } from './courses.service';
import { GrantCourseAccessDto, UpdateCourseDto } from './dto/course-admin.dto';

type StudentRequest = { studentUser: { id: string } };
type AdminRequest = { adminUser?: AdminSessionUser };

// Catalogue « Cours » : connexion obligatoire pour l'élève (décision du
// 28/11/2026), y compris pour le HSK 1 gratuit.
@Controller()
export class CoursesController {
  constructor(private readonly coursesService: CoursesService) {}

  @Get('content/courses')
  @UseGuards(StudentAuthGuard)
  list(@Req() req: StudentRequest) {
    return this.coursesService.listForStudent(req.studentUser.id);
  }

  // Sons des quiz : adressés par leur empreinte (immuables), sans session —
  // le lecteur audio de l'app les met en cache. L'empreinte n'est connue que
  // de qui a reçu les leçons.
  @Get('content/courses/media/:id')
  async media(@Param('id') id: string, @Res() res: Response) {
    const media = await this.coursesService.getMedia(id);
    res.setHeader('Content-Type', media.mime);
    res.setHeader('Content-Length', String(media.sizeBytes));
    res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');
    res.end(Buffer.from(media.bytes));
  }

  @Get('content/courses/:slug')
  @UseGuards(StudentAuthGuard)
  detail(@Param('slug') slug: string, @Req() req: StudentRequest) {
    return this.coursesService.getForStudent(req.studentUser.id, slug);
  }

  @Get('admin/courses')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  adminList() {
    return this.coursesService.listAdmin();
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

  @Delete('admin/courses/accesses/:accessId')
  @UseGuards(AdminAuthGuard, RolesGuard)
  @Roles(InternalRole.ContentManager, InternalRole.Admin, InternalRole.SuperAdmin)
  revoke(@Param('accessId') accessId: string) {
    return this.coursesService.revokeAccess(accessId);
  }
}
