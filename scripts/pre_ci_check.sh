#!/usr/bin/env bash
# pre_ci_check.sh — pré-CI перевірка перед git push у GitHub Actions.
#
# Перевіряє:
#   - наявність .env і обов'язкових змінних
#   - синтаксис YAML workflow (python3 або ruby)
#   - наявність локальних файлів/директорій, на які посилаються workflow (скрипти, плата, схема)
#   - чи не комітиться .env або out/ (за .gitignore)
#
# Викликати перед git push. Виходить з кодом 1 при критичних помилках.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKFLOWS_DIR="$ROOT_DIR/.github/workflows"
ENV_FILE="$ROOT_DIR/.env"

ERRORS=0
WARNINGS=0

log_err() { echo "[ERROR] $*" >&2; ERRORS=$((ERRORS + 1)); }
log_ok()  { echo "[OK] $*"; }
log_warn(){ echo "[WARN] $*"; WARNINGS=$((WARNINGS + 1)); }

echo "=== pré-CI check for ne555-tester ==="
echo ""

# --- 1. .env ---------------------------------------------------------------
if [[ ! -f "$ENV_FILE" ]]; then
  log_warn "$ENV_FILE не знайдено. Скопіюйте .env.example у .env і заповніть перед пушем."
else
  log_ok ".env знайдено"
  # shellcheck disable=SC1090
  set -a; . "$ENV_FILE"; set +a
  for var in GITHUB_OWNER GITHUB_REPO GITHUB_TOKEN; do
    if [[ -z "${!var:-}" ]]; then
      log_err "$var не встановлено в .env"
    else
      log_ok "$var встановлено"
    fi
  done
fi

# --- 2. Workflow файли -----------------------------------------------------
if [[ ! -d "$WORKFLOWS_DIR" ]]; then
  log_err "Директорія $WORKFLOWS_DIR не знайдена"
else
  log_ok "Директорія workflows знайдена"
  for wf in "$WORKFLOWS_DIR"/*.yml "$WORKFLOWS_DIR"/*.yaml; do
    [[ -f "$wf" ]] || continue
    wf_name="$(basename "$wf")"
    log_ok "Workflow: $wf_name"

    # YAML синтаксис
    if command -v python3 >/dev/null 2>&1; then
      if python3 -c "import yaml,sys; yaml.safe_load(open('$wf'))" 2>/dev/null; then
        log_ok "  YAML синтаксис коректний"
      else
        log_err "  YAML синтаксис некоректний: $wf_name"
      fi
    elif command -v ruby >/dev/null 2>&1; then
      if ruby -e "require 'yaml'; YAML.load_file('$wf')" 2>/dev/null; then
        log_ok "  YAML синтаксис коректний (ruby)"
      else
        log_err "  YAML синтаксис некоректний: $wf_name"
      fi
    else
      log_warn "  Немає python3/ruby для перевірки YAML — пропускаємо"
    fi

    # Перевірка ścieжок до локальних файлів/директорій у workflow.
    # Шукаємо лише реальні ścieжки проєкту (не actions/checkout@v4, не run: |).
    while IFS= read -r ref; do
      local_path="$ROOT_DIR/$ref"
      if [[ -e "$local_path" ]]; then
        log_ok "  ścieжка існує: $ref"
      else
        # out/, docs/ та enclosure/box_*.stl|png створюються саме в CI — це не помилка локально
        if [[ "$ref" == "out/"* || "$ref" == "docs/"* || "$ref" == "enclosure/box_"* ]]; then
          log_warn "  ścieжка буде створена в CI (не існує локально): $ref"
        else
          log_err "  ścieжка НЕ існує: $ref (посилання у $wf_name)"
        fi
      fi
    done < <(grep -oE '(scripts|hardware|enclosure|docs)/[A-Za-z0-9_./-]+' "$wf" || true)
  done
fi

# --- 3. Скрипти, на які посилається workflow -------------------------------
for script in scripts/check_single_layer.py scripts/route_single_layer.py scripts/ci_run.sh; do
  if [[ -f "$ROOT_DIR/$script" ]]; then
    log_ok "Скрипт існує: $script"
  else
    log_err "Скрипт НЕ знайдено: $script"
  fi
done

# --- 4. Файл плати (board.kicad_pcb) ---------------------------------------
if [[ -f "$ROOT_DIR/hardware/board.kicad_pcb" ]]; then
  log_ok "Плата знайдена: hardware/board.kicad_pcb"
else
  log_err "Плата НЕ знайдена: hardware/board.kicad_pcb (workflow очікує цей файл)"
fi

# --- 5. .gitignore — чи не комітимо .env / out -----------------------------
if [[ -f "$ROOT_DIR/.gitignore" ]]; then
  if grep -q '^\.env$' "$ROOT_DIR/.gitignore" 2>/dev/null; then
    log_ok ".env додано у .gitignore"
  else
    log_warn ".env не знайдено у .gitignore (бажано)"
  fi
  if grep -q '^out/$' "$ROOT_DIR/.gitignore" 2>/dev/null; then
    log_ok "out/ додано у .gitignore"
  else
    log_warn "out/ не знайдено у .gitignore"
  fi
fi

echo ""
if [[ $ERRORS -eq 0 ]]; then
  echo "✅ Критичних помилок не знайдено. Можна пушити в GitHub Actions."
  if [[ $WARNINGS -gt 0 ]]; then
    echo "   Уваги: $WARNINGS (не блокують пуш)"
  fi
  exit 0
else
  echo "❌ Знайдено $ERRORS критичних помил(а/и). Виправте перед пушем."
  exit 1
fi
