import { Injectable, Logger } from '@nestjs/common';

/**
 * Sends campaign emails through Resend (same provider + fetch pattern as
 * MagicLinkMailService). Campaign sends are best-effort per recipient: a
 * failure is reported as `false` so the executor records an honest delivery
 * status instead of aborting the whole campaign.
 */
/**
 * Sans délai maximal, un fournisseur muet retenait l'appelant sans fin : la
 * création d'un dossier, ou toute une campagne envoyée en série.
 */
export const MAIL_REQUEST_TIMEOUT_MS = 10_000;

/**
 * Expéditeur de secours. Resend n'accepte que ses domaines vérifiés :
 * `kpbeducation.com` l'est, `kpbeducation.cloud` ne l'est pas (relevé le
 * 24/12/2026).
 */
const DEFAULT_MAIL_FROM = 'KPB Education <no-reply@kpbeducation.com>';

/** Raison donnée par le fournisseur : courte, et sans adresse e-mail. */
async function failureReason(response: Response): Promise<string> {
  try {
    return (await response.text())
      .replace(/[^\s"'<>]+@[^\s"'<>]+/g, '<e-mail>')
      .replace(/\s+/g, ' ')
      .trim()
      .slice(0, 300);
  } catch {
    return '(corps illisible)';
  }
}

@Injectable()
export class CampaignMailService {
  private readonly logger = new Logger(CampaignMailService.name);

  /** Whether an email provider is configured at all. */
  get isEnabled(): boolean {
    return Boolean(process.env.RESEND_API_KEY?.trim());
  }

  async send(
    to: string,
    subject: string,
    text: string,
    options?: { replyTo?: string; headers?: Record<string, string> },
  ): Promise<boolean> {
    const resendKey = process.env.RESEND_API_KEY?.trim();
    if (!resendKey) return false;

    // `||` et non `??` : Compose transmet une variable absente comme une
    // chaîne vide, et un expéditeur vide est refusé (422).
    const from =
      process.env.KPB_CAMPAIGN_MAIL_FROM?.trim() ||
      process.env.KPB_MAGIC_LINK_FROM?.trim() ||
      DEFAULT_MAIL_FROM;

    const replyTo = options?.replyTo?.trim();
    const payload: Record<string, unknown> = {
      from,
      to: [to],
      subject,
      text,
    };
    if (replyTo) payload.reply_to = replyTo;
    // En-têtes ajoutés (ex. `List-Unsubscribe` des e-mails promotionnels).
    if (options?.headers && Object.keys(options.headers).length > 0) {
      payload.headers = options.headers;
    }

    try {
      const response = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${resendKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(payload),
        signal: AbortSignal.timeout(MAIL_REQUEST_TIMEOUT_MS),
      });
      if (!response.ok) {
        this.logger.error(
          `Campaign email provider failed with status ${response.status}: ` +
            (await failureReason(response)),
        );
        return false;
      }
      return true;
    } catch {
      this.logger.error('Campaign email provider request failed.');
      return false;
    }
  }
}
