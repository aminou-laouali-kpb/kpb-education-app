import { describe, expect, it } from "vitest";

import { isSearchableQuery, studentCourseRows } from "./course-access";

const courses = [
  { id: "hsk1", access: "free", status: "published" },
  { id: "hsk2", access: "granted", status: "published" },
  { id: "csca", access: "granted", status: "draft" },
  { id: "old", access: "granted", status: "archived" },
] as const;

describe("accès aux cours vus depuis un élève", () => {
  it("ne liste que les cours réservés non archivés", () => {
    const rows = studentCourseRows({ accesses: [] }, courses);
    expect(rows.map((r) => r.course.id)).toEqual(["hsk2", "csca"]);
    expect(rows.every((r) => r.accessId === null)).toBe(true);
  });

  it("un accès actif donne la ligne à retirer ; un accès révoqué ne compte pas", () => {
    const rows = studentCourseRows(
      {
        accesses: [
          { id: "a1", courseId: "hsk2", grantedBy: "webhook:n8n", expiresAt: null, active: true },
          { id: "a2", courseId: "csca", grantedBy: "x", expiresAt: null, active: false },
        ],
      },
      courses,
    );
    expect(rows[0]).toMatchObject({ accessId: "a1", grantedBy: "webhook:n8n" });
    expect(rows[1].accessId).toBeNull();
  });

  it("la recherche part à deux caractères utiles", () => {
    expect(isSearchableQuery(" a ")).toBe(false);
    expect(isSearchableQuery("aw")).toBe(true);
    expect(isSearchableQuery("a b")).toBe(true);
  });
});
