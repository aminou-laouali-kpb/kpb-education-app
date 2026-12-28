import { Controller, Get, Header, UseGuards } from '@nestjs/common';

import { Roles } from '../../common/decorators/roles.decorator';
import { InternalRole } from '../../common/enums/internal-role.enum';
import { AdminAuthGuard } from '../../common/guards/admin-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { AdminUsageService } from './admin-usage.service';

/**
 * Utilisation de l'app (page « Utilisation » de l'admin).
 *
 * Mêmes rôles que le tableau de bord et les rapports : ce sont des comptages,
 * sans donnée personnelle.
 */
@Controller('admin/usage')
@UseGuards(AdminAuthGuard, RolesGuard)
@Roles(
  InternalRole.Admin,
  InternalRole.SuperAdmin,
  InternalRole.Counselor,
  InternalRole.Commercial,
)
export class AdminUsageController {
  constructor(private readonly adminUsageService: AdminUsageService) {}

  // Réponse d'une session d'administration : aucun cache partagé ne doit la
  // resservir à une requête sans cookie.
  @Get()
  @Header('Cache-Control', 'private, no-store')
  @Header('Vary', 'Cookie')
  getUsage() {
    return this.adminUsageService.getUsage();
  }
}
