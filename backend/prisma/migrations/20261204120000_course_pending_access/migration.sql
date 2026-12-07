-- Accès aux cours promis à une adresse e-mail sans compte (formulaire → n8n,
-- ou saisie dans l'admin) : appliqué dès que l'élève se connecte avec cette
-- adresse. Additif : une table neuve, rien d'existant n'est modifié.

-- CreateTable AcademyCoursePendingAccess
CREATE TABLE "AcademyCoursePendingAccess" (
    "id" TEXT NOT NULL,
    "email" TEXT NOT NULL,
    "courseId" TEXT NOT NULL,
    "grantedBy" TEXT NOT NULL,
    "reason" TEXT,
    "expiresAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AcademyCoursePendingAccess_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "AcademyCoursePendingAccess_email_courseId_key" ON "AcademyCoursePendingAccess"("email", "courseId");
CREATE INDEX "AcademyCoursePendingAccess_courseId_idx" ON "AcademyCoursePendingAccess"("courseId");
ALTER TABLE "AcademyCoursePendingAccess" ADD CONSTRAINT "AcademyCoursePendingAccess_courseId_fkey" FOREIGN KEY ("courseId") REFERENCES "AcademyCourse"("id") ON DELETE CASCADE ON UPDATE CASCADE;
