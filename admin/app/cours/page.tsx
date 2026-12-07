"use client";

import {
  FormEvent,
  type ReactNode,
  useCallback,
  useEffect,
  useState,
} from "react";

import { DashboardShell } from "../../components/dashboard-shell";
import { useLocale } from "../../components/locale-provider";
import {
  AdminTable,
  AdminTableRow,
  Alert,
  Badge,
  Button,
  CellText,
  EmptyState,
  Field,
  Input,
} from "../../components/ui";
import { apiFetch } from "../../lib/api-client";
import {
  isSearchableQuery,
  studentCourseRows,
  type StudentSearchResult,
} from "../../lib/course-access";

/**
 * Catalogue « Cours » (HSK, CSCA, anglais…) : publier, annoncer « bientôt »,
 * ouvrir un cours à tous ou le réserver, et donner ou retirer l'accès élève
 * par élève — en cherchant l'élève par son nom ou son e-mail, ou depuis la
 * fiche d'un cours. Une adresse sans compte reçoit un accès « en attente ».
 * Le contenu arrive par `npm run courses:import` ; cette page ne crée ni
 * n'édite de leçon.
 */

interface CourseLesson {
  id: string;
  slug: string;
  type: string;
  order: number;
  title: { fr: string; en: string };
  youtubeVideoId: string | null;
  durationSeconds: number;
}

interface AdminCourse {
  id: string;
  slug: string;
  level: number | null;
  access: "free" | "granted";
  status: "draft" | "published" | "archived";
  announced: boolean;
  titleFr: string;
  titleEn: string;
  contentVersion: string | null;
  activeAccessCount: number;
  pendingAccessCount: number;
  missingVideoCount: number;
  lessons: CourseLesson[];
}

interface PendingAccessRow {
  id: string;
  email: string;
  grantedBy: string;
  reason: string | null;
  createdAt: string;
}

interface GrantResult {
  pending: boolean;
  email: string;
}

interface CourseAccessRow {
  id: string;
  user: { id: string; fullName: string; email: string };
  grantedBy: string;
  reason: string | null;
  expiresAt: string | null;
  revokedAt: string | null;
  createdAt: string;
  active: boolean;
}

function Cell({ children }: { children: ReactNode }) {
  return <CellText primary={children} />;
}

function minutes(seconds: number): string {
  const total = Math.round(seconds / 60);
  const h = Math.floor(total / 60);
  const m = total % 60;
  return h > 0 ? `${h} h ${String(m).padStart(2, "0")}` : `${m} min`;
}

export default function CoursesPage() {
  const { t, locale } = useLocale();
  const [courses, setCourses] = useState<AdminCourse[]>([]);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [accesses, setAccesses] = useState<CourseAccessRow[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [email, setEmail] = useState("");
  const [reason, setReason] = useState("");
  const [pending, setPending] = useState<PendingAccessRow[]>([]);
  const [query, setQuery] = useState("");
  const [students, setStudents] = useState<StudentSearchResult[] | null>(null);
  const [openStudentId, setOpenStudentId] = useState<string | null>(null);

  const selected = courses.find((c) => c.id === selectedId) ?? null;

  const loadCourses = useCallback(async () => {
    try {
      const data = await apiFetch<{ courses: AdminCourse[] }>("/admin/courses");
      setCourses(data.courses);
      setError(null);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }, []);

  const loadAccesses = useCallback(async (courseId: string) => {
    try {
      const data = await apiFetch<{
        accesses: CourseAccessRow[];
        pending?: PendingAccessRow[];
      }>(`/admin/courses/${courseId}/accesses`);
      setAccesses(data.accesses);
      setPending(data.pending ?? []);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }, []);

  useEffect(() => {
    void loadCourses();
  }, [loadCourses]);

  useEffect(() => {
    if (selected?.access === "granted") void loadAccesses(selected.id);
    else {
      setAccesses([]);
      setPending([]);
    }
  }, [selected?.id, selected?.access, loadAccesses]);

  const runSearch = useCallback(async (q: string) => {
    if (!isSearchableQuery(q)) {
      setStudents(null);
      return;
    }
    try {
      const data = await apiFetch<{ students: StudentSearchResult[] }>(
        `/admin/courses/students?q=${encodeURIComponent(q.trim())}`,
      );
      setStudents(data.students);
      setError(null);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }, []);

  async function search(event: FormEvent) {
    event.preventDefault();
    setNotice(null);
    setBusy(true);
    await runSearch(query);
    setBusy(false);
  }

  async function refreshAfterAccessChange() {
    await Promise.all([
      loadCourses(),
      selected?.access === "granted"
        ? loadAccesses(selected.id)
        : Promise.resolve(),
      students ? runSearch(query) : Promise.resolve(),
    ]);
  }

  async function grantToStudent(courseId: string, userId: string) {
    setBusy(true);
    setNotice(null);
    try {
      await apiFetch(`/admin/courses/${courseId}/accesses`, {
        method: "POST",
        body: { userId },
      });
      await refreshAfterAccessChange();
      setNotice(t("courses.accessGranted"));
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  async function cancelPending(pendingId: string) {
    setBusy(true);
    try {
      await apiFetch(`/admin/courses/pending-accesses/${pendingId}`, {
        method: "DELETE",
      });
      await refreshAfterAccessChange();
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  async function patchCourse(course: AdminCourse, body: Partial<AdminCourse>) {
    setBusy(true);
    setNotice(null);
    try {
      await apiFetch(`/admin/courses/${course.id}`, { method: "PATCH", body });
      await loadCourses();
      setNotice(t("courses.saved"));
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  async function grant(event: FormEvent) {
    event.preventDefault();
    if (!selected) return;
    setBusy(true);
    setNotice(null);
    try {
      const result = await apiFetch<GrantResult>(
        `/admin/courses/${selected.id}/accesses`,
        {
          method: "POST",
          body: { email: email.trim(), reason: reason.trim() || undefined },
        },
      );
      setEmail("");
      setReason("");
      await refreshAfterAccessChange();
      setNotice(
        result.pending
          ? t("courses.accessPending")
          : t("courses.accessGranted"),
      );
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  async function revoke(accessId: string) {
    if (!window.confirm(t("courses.revokeConfirm"))) return;
    setBusy(true);
    try {
      await apiFetch(`/admin/courses/accesses/${accessId}`, {
        method: "DELETE",
      });
      await refreshAfterAccessChange();
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  const title = (c: AdminCourse) => (locale === "en" ? c.titleEn : c.titleFr);

  return (
    <DashboardShell title={t("courses.title")} subtitle={t("courses.subtitle")}>
      {error ? <Alert variant="danger">{error}</Alert> : null}
      {notice ? <Alert variant="success">{notice}</Alert> : null}

      {courses.length === 0 ? (
        <EmptyState title={t("courses.empty")} />
      ) : (
        <AdminTable
          columns={[
            t("courses.colCourse"),
            t("courses.colLessons"),
            t("courses.colAccess"),
            t("courses.colStatus"),
          ]}
          cols="2fr 1fr 1fr 1.2fr"
          footnote={t("courses.importHint")}
        >
          {courses.map((c) => (
            <AdminTableRow
              key={c.id}
              selected={c.id === selectedId}
              onSelect={() => setSelectedId(c.id)}
            >
              <CellText primary={title(c)} sub={c.slug} />
              <Cell>
                {c.lessons.length} ·{" "}
                {minutes(c.lessons.reduce((s, l) => s + l.durationSeconds, 0))}
                {c.missingVideoCount > 0
                  ? ` · ${c.missingVideoCount} ${t("courses.withoutVideo")}`
                  : ""}
              </Cell>
              <Cell>
                {c.access === "free" ? (
                  <Badge variant="success">{t("courses.accessFree")}</Badge>
                ) : (
                  <Badge variant="warning">
                    {t("courses.accessGrantedLabel")} ({c.activeAccessCount}
                    {c.pendingAccessCount > 0
                      ? ` + ${c.pendingAccessCount} ${t("courses.pendingShort")}`
                      : ""}
                    )
                  </Badge>
                )}
              </Cell>
              <Cell>
                {c.status === "published" ? (
                  <Badge variant="success">
                    {t("courses.statusPublished")}
                  </Badge>
                ) : c.announced ? (
                  <Badge variant="info">{t("courses.statusComingSoon")}</Badge>
                ) : (
                  <Badge variant="neutral">{t("courses.statusDraft")}</Badge>
                )}
              </Cell>
            </AdminTableRow>
          ))}
        </AdminTable>
      )}

      <section style={{ marginTop: 24, display: "grid", gap: 12 }}>
        <h2 style={{ margin: 0 }}>{t("courses.studentsTitle")}</h2>
        <p style={{ margin: 0 }}>{t("courses.studentsHelp")}</p>
        <form
          onSubmit={search}
          style={{ display: "flex", gap: 8, flexWrap: "wrap", alignItems: "end" }}
        >
          <Field label={t("courses.studentSearch")}>
            {({ id }) => (
              <Input
                id={id}
                type="search"
                value={query}
                placeholder={t("courses.studentSearchPlaceholder")}
                onChange={(e) => setQuery(e.target.value)}
              />
            )}
          </Field>
          <Button type="submit" disabled={busy || !isSearchableQuery(query)}>
            {t("courses.searchAction")}
          </Button>
        </form>
        {students === null ? null : students.length === 0 ? (
          <EmptyState title={t("courses.noStudent")} />
        ) : (
          <AdminTable
            columns={[
              t("courses.colStudent"),
              t("courses.colEmail"),
              t("courses.colCourses"),
            ]}
            cols="1.5fr 2fr 1fr"
            footnote={
              students.length >= 25 ? t("courses.searchTruncated") : undefined
            }
          >
            {students.map((s) => (
              <AdminTableRow
                key={s.id}
                selected={s.id === openStudentId}
                onSelect={() =>
                  setOpenStudentId(s.id === openStudentId ? null : s.id)
                }
              >
                <Cell>{s.fullName || "—"}</Cell>
                <Cell>{s.email}</Cell>
                <Cell>{s.accesses.filter((a) => a.active).length}</Cell>
              </AdminTableRow>
            ))}
          </AdminTable>
        )}
        {(() => {
          const student = students?.find((s) => s.id === openStudentId);
          if (!student) return null;
          const rows = studentCourseRows(student, courses);
          return (
            <div style={{ display: "grid", gap: 8 }}>
              <h3 style={{ margin: 0 }}>
                {student.fullName || student.email} — {student.email}
              </h3>
              {rows.length === 0 ? (
                <p style={{ margin: 0 }}>{t("courses.noReservedCourse")}</p>
              ) : (
                <AdminTable
                  columns={[
                    t("courses.colCourse"),
                    t("courses.colState"),
                    "",
                  ]}
                  cols="2fr 1.2fr 1fr"
                >
                  {rows.map((r) => (
                    <AdminTableRow key={r.course.id}>
                      <Cell>{title(r.course)}</Cell>
                      <Cell>
                        {r.accessId ? (
                          <Badge variant="success">
                            {t("courses.accessActive")}
                          </Badge>
                        ) : (
                          <Badge variant="neutral">
                            {t("courses.accessNone")}
                          </Badge>
                        )}
                      </Cell>
                      <Cell>
                        {r.accessId ? (
                          <Button
                            size="sm"
                            variant="ghost"
                            disabled={busy}
                            onClick={() => void revoke(r.accessId!)}
                          >
                            {t("courses.revoke")}
                          </Button>
                        ) : (
                          <Button
                            size="sm"
                            disabled={busy}
                            onClick={() =>
                              void grantToStudent(r.course.id, student.id)
                            }
                          >
                            {t("courses.grant")}
                          </Button>
                        )}
                      </Cell>
                    </AdminTableRow>
                  ))}
                </AdminTable>
              )}
            </div>
          );
        })()}
      </section>

      {selected ? (
        <section style={{ marginTop: 24, display: "grid", gap: 16 }}>
          <h2 style={{ margin: 0 }}>{title(selected)}</h2>
          <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
            {selected.status === "published" ? (
              <Button
                variant="dangerOutline"
                disabled={busy}
                onClick={() => {
                  if (window.confirm(t("courses.unpublishConfirm"))) {
                    void patchCourse(selected, { status: "draft" });
                  }
                }}
              >
                {t("courses.unpublish")}
              </Button>
            ) : (
              <Button
                disabled={busy || selected.lessons.length === 0}
                onClick={() => {
                  if (window.confirm(t("courses.publishConfirm"))) {
                    void patchCourse(selected, { status: "published" });
                  }
                }}
              >
                {t("courses.publish")}
              </Button>
            )}
            {selected.status !== "published" ? (
              <Button
                variant="secondary"
                disabled={busy}
                onClick={() =>
                  void patchCourse(selected, { announced: !selected.announced })
                }
              >
                {selected.announced
                  ? t("courses.unannounce")
                  : t("courses.announce")}
              </Button>
            ) : null}
            <Button
              variant="secondary"
              disabled={busy}
              onClick={() => {
                const toFree = selected.access === "granted";
                if (
                  window.confirm(
                    t(
                      toFree
                        ? "courses.makeFreeConfirm"
                        : "courses.makeReservedConfirm",
                    ),
                  )
                ) {
                  void patchCourse(selected, {
                    access: toFree ? "free" : "granted",
                  });
                }
              }}
            >
              {selected.access === "granted"
                ? t("courses.makeFree")
                : t("courses.makeReserved")}
            </Button>
          </div>

          {selected.access === "granted" ? (
            <div style={{ display: "grid", gap: 12 }}>
              <h3 style={{ margin: 0 }}>{t("courses.accessesTitle")}</h3>
              <p style={{ margin: 0 }}>{t("courses.accessesHelp")}</p>
              <form
                onSubmit={grant}
                style={{
                  display: "flex",
                  gap: 8,
                  flexWrap: "wrap",
                  alignItems: "end",
                }}
              >
                <Field label={t("courses.studentEmail")}>
                  {({ id }) => (
                    <Input
                      id={id}
                      type="email"
                      required
                      value={email}
                      onChange={(e) => setEmail(e.target.value)}
                    />
                  )}
                </Field>
                <Field label={t("courses.reason")}>
                  {({ id }) => (
                    <Input
                      id={id}
                      value={reason}
                      placeholder={t("courses.reasonPlaceholder")}
                      onChange={(e) => setReason(e.target.value)}
                    />
                  )}
                </Field>
                <Button type="submit" disabled={busy || !email.trim()}>
                  {t("courses.grant")}
                </Button>
              </form>
              {accesses.length === 0 ? (
                <EmptyState title={t("courses.noAccess")} />
              ) : (
                <AdminTable
                  columns={[
                    t("courses.colStudent"),
                    t("courses.colReason"),
                    t("courses.colState"),
                    "",
                  ]}
                  cols="2fr 1.5fr 1fr 0.8fr"
                >
                  {accesses.map((a) => (
                    <AdminTableRow key={a.id}>
                      <Cell>
                        {a.user.fullName} — {a.user.email}
                      </Cell>
                      <Cell>{a.reason ?? "—"}</Cell>
                      <Cell>
                        {a.active ? (
                          <Badge variant="success">
                            {t("courses.accessActive")}
                          </Badge>
                        ) : (
                          <Badge variant="neutral">
                            {t("courses.accessInactive")}
                          </Badge>
                        )}
                      </Cell>
                      <Cell>
                        {a.active ? (
                          <Button
                            size="sm"
                            variant="ghost"
                            disabled={busy}
                            onClick={() => void revoke(a.id)}
                          >
                            {t("courses.revoke")}
                          </Button>
                        ) : null}
                      </Cell>
                    </AdminTableRow>
                  ))}
                </AdminTable>
              )}
              {pending.length > 0 ? (
                <AdminTable
                  title={t("courses.pendingTitle")}
                  columns={[t("courses.colEmail"), t("courses.colReason"), ""]}
                  cols="2fr 1.5fr 0.8fr"
                  footnote={t("courses.pendingHelp")}
                >
                  {pending.map((p) => (
                    <AdminTableRow key={p.id}>
                      <Cell>{p.email}</Cell>
                      <Cell>{p.reason ?? p.grantedBy}</Cell>
                      <Cell>
                        <Button
                          size="sm"
                          variant="ghost"
                          disabled={busy}
                          onClick={() => void cancelPending(p.id)}
                        >
                          {t("courses.cancelPending")}
                        </Button>
                      </Cell>
                    </AdminTableRow>
                  ))}
                </AdminTable>
              ) : null}
            </div>
          ) : (
            <p style={{ margin: 0 }}>{t("courses.freeHelp")}</p>
          )}

          <AdminTable
            title={t("courses.lessonsTitle")}
            columns={[
              "#",
              t("courses.colLesson"),
              t("courses.colType"),
              t("courses.colDuration"),
            ]}
            cols="0.4fr 3fr 1fr 0.8fr"
          >
            {selected.lessons.map((l) => (
              <AdminTableRow key={l.id}>
                <Cell>{String(l.order).padStart(2, "0")}</Cell>
                <Cell>
                  {l.youtubeVideoId ? (
                    <a
                      href={`https://youtu.be/${l.youtubeVideoId}`}
                      target="_blank"
                      rel="noreferrer"
                    >
                      {locale === "en" ? l.title.en : l.title.fr}
                    </a>
                  ) : (
                    <>
                      {locale === "en" ? l.title.en : l.title.fr}{" "}
                      <Badge variant="warning">{t("courses.noVideoYet")}</Badge>
                    </>
                  )}
                </Cell>
                <Cell>{l.type}</Cell>
                <Cell>{minutes(l.durationSeconds)}</Cell>
              </AdminTableRow>
            ))}
          </AdminTable>
        </section>
      ) : null}
    </DashboardShell>
  );
}
