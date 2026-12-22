-- Suivi des demandes : qui a contacté l'élève, quand, et si l'équipe a bien
-- reçu l'alerte « nouveau dossier ». Additif : l'API précédente ignore ces
-- colonnes, un retour arrière du code ne demande aucun retour de schéma.
ALTER TABLE "Case"
  ADD COLUMN "firstContactAt" TIMESTAMP(3),
  ADD COLUMN "lastContactAt" TIMESTAMP(3),
  ADD COLUMN "lastContactByName" TEXT,
  ADD COLUMN "teamAlertedAt" TIMESTAMP(3),
  ADD COLUMN "teamAlertAttempts" INTEGER NOT NULL DEFAULT 0;

-- Les dossiers existants ont déjà eu leur unique tentative d'alerte. Sans cette
-- ligne, la reprise des alertes les verrait tous comme « jamais annoncés ».
UPDATE "Case" SET "teamAlertedAt" = "createdAt";

-- Une réponse de l'équipe dans le fil est un contact déjà prouvé.
UPDATE "Case" c
SET "firstContactAt" = m.first_at, "lastContactAt" = m.last_at
FROM (
  SELECT "caseId", MIN("createdAt") AS first_at, MAX("createdAt") AS last_at
  FROM "CaseMessage"
  WHERE "senderRole" NOT IN ('student', 'system')
  GROUP BY "caseId"
) m
WHERE m."caseId" = c."id";

-- Un dossier classé (qualifié, converti, perdu…) a forcément été traité.
UPDATE "Case"
SET "firstContactAt" = COALESCE("lastCommercialInteractionAt", "updatedAt"),
    "lastContactAt" = COALESCE("lastCommercialInteractionAt", "updatedAt")
WHERE "firstContactAt" IS NULL
  AND "leadTag" IS NOT NULL
  AND "leadTag" <> 'to_follow_up';

-- File « à traiter » : dossiers jamais contactés, du plus récent au plus ancien.
CREATE INDEX "Case_firstContactAt_createdAt_idx" ON "Case"("firstContactAt", "createdAt");
