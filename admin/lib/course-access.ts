/**
 * Accès aux cours, vus depuis un élève : pour chaque cours réservé, a-t-il
 * l'accès, et par quelle ligne le retirer. Les cours gratuits n'apparaissent
 * pas : ils sont ouverts à tout élève connecté, il n'y a rien à accorder.
 */
export interface CourseAccessSummary {
  id: string;
  courseId: string;
  grantedBy: string;
  expiresAt: string | null;
  active: boolean;
}

export interface StudentSearchResult {
  id: string;
  fullName: string;
  email: string;
  country: string;
  createdAt: string;
  accesses: CourseAccessSummary[];
}

export interface ReservableCourse {
  id: string;
  access: "free" | "granted";
  status: "draft" | "published" | "archived";
}

export interface StudentCourseRow<C extends ReservableCourse> {
  course: C;
  /** Ligne d'accès active (à retirer), ou `null` si l'élève n'a pas l'accès. */
  accessId: string | null;
  grantedBy: string | null;
  expiresAt: string | null;
}

export function studentCourseRows<C extends ReservableCourse>(
  student: Pick<StudentSearchResult, "accesses">,
  courses: readonly C[],
): StudentCourseRow<C>[] {
  return courses
    .filter((c) => c.access === "granted" && c.status !== "archived")
    .map((course) => {
      const access =
        student.accesses.find((a) => a.courseId === course.id && a.active) ??
        null;
      return {
        course,
        accessId: access?.id ?? null,
        grantedBy: access?.grantedBy ?? null,
        expiresAt: access?.expiresAt ?? null,
      };
    });
}

/** La recherche part à partir de deux caractères utiles. */
export function isSearchableQuery(query: string): boolean {
  return query.replace(/\s+/g, "").length >= 2;
}
