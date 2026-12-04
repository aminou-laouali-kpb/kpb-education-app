-- Catalogue « Cours » (HSK 1 → 4) : le modèle « Academy » dormant devient un
-- catalogue de cours vidéo gratuits (`free`) ou réservés (`granted`, ouverts
-- élève par élève par l'équipe). Additif : aucune donnée existante n'est
-- perdue ; les lignes déjà présentes (s'il y en a) reçoivent leur id comme slug.

-- CreateEnum
CREATE TYPE "CourseAccess" AS ENUM ('free', 'granted');

-- AlterTable AcademyCourse
ALTER TABLE "AcademyCourse"
  ADD COLUMN "slug" TEXT,
  ADD COLUMN "track" TEXT NOT NULL DEFAULT 'hsk',
  ADD COLUMN "level" INTEGER,
  ADD COLUMN "order" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "access" "CourseAccess" NOT NULL DEFAULT 'free',
  ADD COLUMN "announced" BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN "contentVersion" TEXT,
  ADD COLUMN "guideMediaId" TEXT,
  ALTER COLUMN "priceXOF" DROP NOT NULL,
  ALTER COLUMN "priceEUR" DROP NOT NULL;
UPDATE "AcademyCourse" SET "slug" = "id" WHERE "slug" IS NULL;
ALTER TABLE "AcademyCourse" ALTER COLUMN "slug" SET NOT NULL;
CREATE UNIQUE INDEX "AcademyCourse_slug_key" ON "AcademyCourse"("slug");
CREATE INDEX "AcademyCourse_track_order_idx" ON "AcademyCourse"("track", "order");

-- AlterTable AcademyLesson
ALTER TABLE "AcademyLesson"
  ADD COLUMN "slug" TEXT,
  ADD COLUMN "type" TEXT NOT NULL DEFAULT 'lesson',
  ADD COLUMN "youtubeVideoId" TEXT,
  ADD COLUMN "partIndex" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "partTitleFr" TEXT,
  ADD COLUMN "partTitleEn" TEXT,
  ADD COLUMN "quiz" JSONB;
UPDATE "AcademyLesson" SET "slug" = "id" WHERE "slug" IS NULL;
ALTER TABLE "AcademyLesson" ALTER COLUMN "slug" SET NOT NULL;
CREATE UNIQUE INDEX "AcademyLesson_courseId_slug_key" ON "AcademyLesson"("courseId", "slug");
CREATE INDEX "AcademyLesson_courseId_order_idx" ON "AcademyLesson"("courseId", "order");
ALTER TABLE "AcademyLesson" DROP CONSTRAINT "AcademyLesson_courseId_fkey";
ALTER TABLE "AcademyLesson" ADD CONSTRAINT "AcademyLesson_courseId_fkey" FOREIGN KEY ("courseId") REFERENCES "AcademyCourse"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- CreateTable AcademyCourseAccess
CREATE TABLE "AcademyCourseAccess" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "courseId" TEXT NOT NULL,
    "grantedBy" TEXT NOT NULL,
    "reason" TEXT,
    "expiresAt" TIMESTAMP(3),
    "revokedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AcademyCourseAccess_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "AcademyCourseAccess_userId_courseId_key" ON "AcademyCourseAccess"("userId", "courseId");
CREATE INDEX "AcademyCourseAccess_courseId_idx" ON "AcademyCourseAccess"("courseId");
ALTER TABLE "AcademyCourseAccess" ADD CONSTRAINT "AcademyCourseAccess_userId_fkey" FOREIGN KEY ("userId") REFERENCES "UserProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "AcademyCourseAccess" ADD CONSTRAINT "AcademyCourseAccess_courseId_fkey" FOREIGN KEY ("courseId") REFERENCES "AcademyCourse"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- CreateTable AcademyMedia (sons des quiz, adressés par SHA-256)
CREATE TABLE "AcademyMedia" (
    "id" TEXT NOT NULL,
    "mime" TEXT NOT NULL,
    "sizeBytes" INTEGER NOT NULL,
    "bytes" BYTEA NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AcademyMedia_pkey" PRIMARY KEY ("id")
);
