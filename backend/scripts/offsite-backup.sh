#!/bin/sh
# Copie chiffrée des sauvegardes HORS du serveur, lancée par le service
# `backup-offsite` de docker-compose.yml (image rclone).
#
# `db-backup` écrit dans ./backups, sur le disque même de la base : si le VPS
# disparaît, base, pièces des élèves et sauvegardes disparaissent ensemble.
#
# Usage (la commande par défaut est `loop`) :
#   loop            copie, vérifie, attend, recommence
#   once            une seule copie vérifiée ; sort en erreur si elle échoue
#   list            liste les sauvegardes présentes hors du serveur
#   fetch FICHIER   rapporte une sauvegarde, déchiffrée, dans $RESTORE_DIR
#
# Trois choix :
#   - `copy`, jamais `sync` : rien n'est effacé à distance. Un effacement local
#     (erreur, rançongiciel) ne se propage pas. La purge est une règle de cycle
#     de vie du bucket ; la clé d'accès n'a pas besoin du droit de suppression.
#   - chiffré ici, avant l'envoi : l'hébergeur ne voit ni le contenu (passeports,
#     relevés) ni les noms de fichiers.
#   - vérifié : `cryptcheck` compare les empreintes après chaque passage. Le
#     conteneur n'est « healthy » qu'après une copie vérifiée récente.
set -eu
if (set -o pipefail) 2>/dev/null; then set -o pipefail; fi
umask 077

: "${BACKUP_DIR:=/backups}"
: "${RESTORE_DIR:=/restore}"
: "${OFFSITE_PREFIX:=kpb-backups}"
: "${OFFSITE_INTERVAL_SECONDS:=21600}" # 6 h ; les dumps sont quotidiens
: "${OFFSITE_RETRY_SECONDS:=900}"
: "${OFFSITE_STAMP:=/tmp/offsite-ok}"

log() { echo "[backup-offsite] $(date -u +%FT%TZ) $*"; }

missing=""
[ -n "${OFFSITE_BUCKET:-}" ] || missing="$missing KPB_OFFSITE_BUCKET"
[ -n "${OFFSITE_PASSPHRASE:-}" ] || missing="$missing KPB_OFFSITE_PASSPHRASE"
[ -n "${RCLONE_CONFIG_OFFSITE_ENDPOINT:-}" ] || missing="$missing KPB_OFFSITE_ENDPOINT"
[ -n "${RCLONE_CONFIG_OFFSITE_ACCESS_KEY_ID:-}" ] || missing="$missing KPB_OFFSITE_ACCESS_KEY_ID"
[ -n "${RCLONE_CONFIG_OFFSITE_SECRET_ACCESS_KEY:-}" ] || missing="$missing KPB_OFFSITE_SECRET_ACCESS_KEY"
if [ -n "$missing" ]; then
  log "ERROR: off-site copy not configured, missing:$missing"
  exit 2
fi
# Une phrase courte rendrait le chiffrement illusoire.
if [ "${#OFFSITE_PASSPHRASE}" -lt 20 ]; then
  log "ERROR: KPB_OFFSITE_PASSPHRASE must be at least 20 characters"
  exit 2
fi

# rclone attend la phrase « obscurcie ». Lue sur l'entrée standard : elle
# n'apparaît pas dans la liste des processus.
RCLONE_CONFIG_VAULT_PASSWORD="$(printf '%s' "$OFFSITE_PASSPHRASE" | rclone obscure -)"
export RCLONE_CONFIG_VAULT_PASSWORD
export RCLONE_CONFIG_VAULT_TYPE=crypt
export RCLONE_CONFIG_VAULT_REMOTE="offsite:${OFFSITE_BUCKET}/${OFFSITE_PREFIX}"
export RCLONE_CONFIG_OFFSITE_TYPE=s3
# Une clé limitée à un bucket n'a pas le droit de le créer ni de le tester.
export RCLONE_CONFIG_OFFSITE_NO_CHECK_BUCKET=true
unset OFFSITE_PASSPHRASE

# Seulement des sauvegardes terminées : jamais les `.tmp` en cours d'écriture.
filters() {
  set -- --include 'kpb-*.sql.gz' --include 'kpb-uploads-*.tar.gz' \
    --include 'predeploy-*.dump' --max-depth 1 "$@"
  rclone "$command" "$@"
}

copy_once() {
  command=copy
  # --immutable : un fichier déjà copié n'est jamais remplacé par une version
  # différente (sauvegarde locale altérée après coup).
  if ! filters "$BACKUP_DIR" vault: --immutable --stats-one-line --stats 0 -q; then
    log "ERROR: copy failed"
    return 1
  fi
  command=cryptcheck
  if ! filters "$BACKUP_DIR" vault: --one-way -q; then
    log "ERROR: copied files do not match the local backups"
    return 1
  fi
  newest="$(rclone lsf vault: --max-depth 1 --include 'kpb-*.sql.gz' -q | sort | tail -n 1)"
  if [ -z "$newest" ]; then
    log "ERROR: no database dump found off-site"
    return 1
  fi
  date -u +%s > "$OFFSITE_STAMP"
  log "off-site copy verified, newest database dump: $newest"
}

case "${1:-loop}" in
  loop)
    while true; do
      if copy_once; then
        sleep "$OFFSITE_INTERVAL_SECONDS"
      else
        sleep "$OFFSITE_RETRY_SECONDS"
      fi
    done
    ;;
  once) copy_once ;;
  list) rclone lsl vault: --max-depth 1 | sort -k4 ;;
  fetch)
    file="${2:-}"
    case "$file" in
      ''|*/*) log "ERROR: usage: fetch <nom exact du fichier, voir list>"; exit 2 ;;
    esac
    mkdir -p "$RESTORE_DIR"
    rclone copyto "vault:$file" "$RESTORE_DIR/$file"
    log "restored $RESTORE_DIR/$file"
    ;;
  *) log "ERROR: unknown command '$1' (loop, once, list, fetch)"; exit 2 ;;
esac
