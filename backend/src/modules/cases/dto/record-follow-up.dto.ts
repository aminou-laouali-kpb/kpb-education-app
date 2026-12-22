import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';

import {
  CONTACT_CHANNELS,
  FOLLOW_UP_OUTCOMES,
  type ContactChannel,
  type FollowUpOutcome,
} from '../case-follow-up';

/** `POST /admin/cases/:id/follow-up` : l'équipe dit où en est la demande. */
export class RecordFollowUpDto {
  @IsIn(FOLLOW_UP_OUTCOMES)
  outcome!: FollowUpOutcome;

  /** Par où l'élève a été contacté. Sans effet sur « perdu » et « remis ». */
  @IsOptional()
  @IsIn(CONTACT_CHANNELS)
  channel?: ContactChannel;

  /** Précision réservée à l'équipe, gardée dans les notes internes. */
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string;
}
