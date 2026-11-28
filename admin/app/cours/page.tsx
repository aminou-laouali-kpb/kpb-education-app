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

/**
 * Catalogue « Cours » (HSK 1 → 4) : publier, annoncer « bientôt », et ouvrir
 * un cours réservé élève par élève (candidats bourse CSC). Le contenu arrive
 * par `npm run courses:import` ; cette page ne crée ni n'édite de leçon.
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
  lessons: CourseLesson[];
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
      const data = await apiFetch<{ accesses: CourseAccessRow[] }>(
        `/admin/courses/${courseId}/accesses`,
      );
      setAccesses(data.accesses);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }, []);

  useEffect(() => {
    void loadCourses();
  }, [loadCourses]);

  useEffect(() => {
    if (selected?.access === "granted") void loadAccesses(selected.id);
    else setAccesses([]);
  }, [selected?.id, selected?.access, loadAccesses]);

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
      await apiFetch(`/admin/courses/${selected.id}/accesses`, {
        method: "POST",
        body: { email: email.trim(), reason: reason.trim() || undefined },
      });
      setEmail("");
      setReason("");
      await Promise.all([loadAccesses(selected.id), loadCourses()]);
      setNotice(t("courses.accessGranted"));
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  async function revoke(accessId: string) {
    if (!selected) return;
    if (!window.confirm(t("courses.revokeConfirm"))) return;
    setBusy(true);
    try {
      await apiFetch(`/admin/courses/accesses/${accessId}`, {
        method: "DELETE",
      });
      await Promise.all([loadAccesses(selected.id), loadCourses()]);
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
              <Cell>{title(c)}</Cell>
              <Cell>
                {c.lessons.length} ·{" "}
                {minutes(c.lessons.reduce((s, l) => s + l.durationSeconds, 0))}
              </Cell>
              <Cell>
                {c.access === "free" ? (
                  <Badge variant="success">{t("courses.accessFree")}</Badge>
                ) : (
                  <Badge variant="warning">
                    {t("courses.accessGrantedLabel")} ({c.activeAccessCount})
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
                  ) : locale === "en" ? (
                    l.title.en
                  ) : (
                    l.title.fr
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
