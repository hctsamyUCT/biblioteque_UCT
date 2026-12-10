#!/usr/bin/env bash
# Télécharge (ou met à jour) les dépôts de référence dans references/.
# Usage : bash scripts/fetch-references.sh
# Ces dépôts ne sont pas versionnés (voir .gitignore) ; ce script les recrée.

set -uo pipefail

REPOS=(
  "lucasfhs/library-manager-app"
  "demirelfth/library-management-system"
  "dawoodmuzammil/library_management_system"
  "reactchartjs/react-chartjs-2"
  "shadcn-ui/ui"
  "node-cron/node-cron"
)

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/references"
mkdir -p "$DEST"

failures=0
for repo in "${REPOS[@]}"; do
  name="${repo##*/}"
  printf '== %-28s ' "$name"

  if [ -d "$DEST/$name/.git" ]; then
    if ( cd "$DEST/$name" && git pull --ff-only -q >/dev/null 2>&1 ); then
      echo "mis à jour"
    else
      echo "déjà présent (mise à jour impossible, on garde la copie locale)"
    fi
    continue
  fi

  ok=0
  for attempt in 1 2 3 4 5; do
    if git clone --depth 1 -q "https://github.com/$repo.git" "$DEST/$name" 2>/dev/null; then
      ok=1
      break
    fi
    echo "  tentative $attempt échouée, nouvelle tentative..."
    sleep 3
  done

  if [ "$ok" = 1 ]; then
    echo "OK"
  else
    echo "ÉCHEC (réseau ?) — relancer le script"
    failures=$((failures + 1))
  fi
done

echo
if [ "$failures" -eq 0 ]; then
  echo "Tous les dépôts sont disponibles dans references/."
else
  echo "$failures dépôt(s) manquant(s). Vérifiez la connexion puis relancez."
fi
exit "$failures"
