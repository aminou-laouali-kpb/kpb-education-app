import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsDateString,
  IsEmail,
  IsIn,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';

export class UpdateCourseDto {
  @IsOptional()
  @IsIn(['draft', 'published', 'archived'])
  status?: 'draft' | 'published' | 'archived';

  @IsOptional()
  @IsBoolean()
  announced?: boolean;

  @IsOptional()
  @IsIn(['free', 'granted'])
  access?: 'free' | 'granted';
}

/** L'élève est désigné par son compte (`userId`) ou par son e-mail. */
export class GrantCourseAccessDto {
  @IsOptional()
  @IsEmail()
  @MaxLength(254)
  email?: string;

  @IsOptional()
  @IsString()
  @MaxLength(64)
  userId?: string;

  @IsOptional()
  @IsString()
  @MaxLength(300)
  reason?: string;

  @IsOptional()
  @IsDateString()
  expiresAt?: string;
}

export class SearchStudentsQueryDto {
  @IsString()
  @MinLength(2)
  @MaxLength(120)
  q!: string;
}

/**
 * Corps envoyé par n8n (formulaire Google → webhook). `courses` porte des
 * slugs de cours (`hsk-2`, `csca-maths`…).
 */
export class CourseAccessWebhookDto {
  @IsEmail()
  @MaxLength(254)
  email!: string;

  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(20)
  @IsString({ each: true })
  @MaxLength(60, { each: true })
  courses!: string[];

  @IsOptional()
  @IsIn(['grant', 'revoke'])
  action?: 'grant' | 'revoke';

  @IsOptional()
  @IsString()
  @MaxLength(300)
  reason?: string;

  @IsOptional()
  @IsDateString()
  expiresAt?: string;
}
