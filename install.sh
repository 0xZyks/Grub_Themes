# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    install.sh                                         :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: tsignori <tsignori@student.42perpignan.fr  +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2025/12/05 11:09:40 by tsignori          #+#    #+#              #
#    Updated: 2025/12/05 11:24:22 by tsignori         ###   ########.fr        #
#                                                                              #
# **************************************************************************** #

#!/usr/bin/env bash
set -euo pipefail

# --- Localisation du script + dossier Themes dans le repo ---
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
THEME_SRC_DIR="$SCRIPT_DIR/Themes"   # <== relatif au repo, universel

# --- Chemins système (à adapter si besoin) ---
THEME_DST_DIR="/boot/grub/themes"
GRUB_DEFAULT="/etc/default/grub"
GRUB_CFG="/boot/grub/grub.cfg"
THEME_FILE_NAME="theme.txt"

require_cmd() {
  for cmd in "$@"; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      echo "Erreur: commande '$cmd' introuvable. Installe '$cmd' d'abord."
      exit 1
    fi
  done
}

require_cmd find sudo grub-mkconfig rsync

if [ ! -d "$THEME_SRC_DIR" ]; then
  echo "Erreur: dossier Themes introuvable : $THEME_SRC_DIR"
  exit 1
fi

# --- Récupère la liste des thèmes dispo dans ./Themes ---
mapfile -t themes < <(find "$THEME_SRC_DIR" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort)

if [ "${#themes[@]}" -eq 0 ]; then
  echo "Aucun thème trouvé dans $THEME_SRC_DIR"
  exit 1
fi

# --- Menu flèches ↑ ↓ ---
choose_from_list() {
  local -n __result=$1
  shift
  local options=("$@")
  local index=0

  while true; do
    clear
    echo "Choisis un thème avec ↑ ↓ puis Entrée :"
    echo

    for i in "${!options[@]}"; do
      if [[ $i -eq $index ]]; then
        printf " > %s\n" "${options[$i]}"
      else
        printf "   %s\n" "${options[$i]}"
      fi
    done

    read -rsn1 key
    case "$key" in
      "") # Entrée
        __result="${options[$index]}"
        return 0
        ;;
      $'\x1b')
        read -rsn2 -t 0.001 rest || true
        key+="$rest"
        case "$key" in
          $'\x1b[A') (( index > 0 )) && (( index-- )) ;; # haut
          $'\x1b[B') (( index < ${#options[@]} - 1 )) && (( index++ )) ;; # bas
        esac
        ;;
    esac
  done
}

selected_theme=""
choose_from_list selected_theme "${themes[@]}"

clear
echo "Thème sélectionné : $selected_theme"
echo

SRC_PATH="$THEME_SRC_DIR/$selected_theme"
DST_PATH="$THEME_DST_DIR/$selected_theme"
THEME_FILE="$DST_PATH/$THEME_FILE_NAME"

# --- Copie du thème dans /boot/grub/themes/<ThemeName> ---
echo "[1/3] Copie du thème dans $DST_PATH ..."
sudo mkdir -p "$DST_PATH"
sudo rsync -a --delete "$SRC_PATH/" "$DST_PATH/"

if ! sudo test -f "$THEME_FILE"; then
  echo "Attention: fichier $THEME_FILE introuvable."
  echo "Vérifie que le fichier principal du thème est bien '$THEME_FILE_NAME'."
  exit 1
fi

# --- Mise à jour de /etc/default/grub ---
echo "[2/3] Mise à jour de $GRUB_DEFAULT ..."
sudo cp "$GRUB_DEFAULT" "${GRUB_DEFAULT}.bak.$(date +%Y%m%d-%H%M%S)"

THEME_LINE="GRUB_THEME=\"$THEME_FILE\""

if sudo grep -q '^GRUB_THEME=' "$GRUB_DEFAULT"; then
  sudo sed -i "s|^GRUB_THEME=.*|$THEME_LINE|" "$GRUB_DEFAULT"
else
  echo "" | sudo tee -a "$GRUB_DEFAULT" >/dev/null
  echo "$THEME_LINE" | sudo tee -a "$GRUB_DEFAULT" >/dev/null
fi

# --- Regénération de grub.cfg ---
echo "[3/3] Regénération de $GRUB_CFG ..."
sudo grub-mkconfig -o "$GRUB_CFG"

echo
echo "✅ Thème '$selected_theme' installé."
echo "   GRUB_THEME est maintenant : $THEME_FILE"
echo "   Backup de $GRUB_DEFAULT créée en : ${GRUB_DEFAULT}.bak.*"
