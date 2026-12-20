#!/bin/sh
# Instala ou atualiza o widget de contribuições do GitHub no KDE Plasma 6.
#
#   ./install.sh            instala (ou atualiza, se já estiver instalado)
#   ./install.sh --remove   remove o widget

set -e

ID="com.github.contribgraph"
DIR="$(cd "$(dirname "$0")" && pwd)/github-contrib"
INSTALLED="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/$ID"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "Erro: kpackagetool6 não encontrado. Este widget precisa do KDE Plasma 6." >&2
    exit 1
fi

if [ "$1" = "--remove" ]; then
    if [ -d "$INSTALLED" ]; then
        kpackagetool6 -t Plasma/Applet -r "$ID"
        echo "Widget removido."
    else
        echo "O widget não está instalado."
    fi
    exit 0
fi

if [ ! -f "$DIR/metadata.json" ]; then
    echo "Erro: não encontrei a pasta do widget em $DIR" >&2
    exit 1
fi

if [ -d "$INSTALLED" ]; then
    kpackagetool6 -t Plasma/Applet -u "$DIR"
    echo
    echo "Widget atualizado. Para a versão nova aparecer, reinicie o Plasma:"
    echo "  systemctl --user restart plasma-plasmashell"
else
    kpackagetool6 -t Plasma/Applet -i "$DIR"
    echo
    echo "Widget instalado. Para colocar na área de trabalho:"
    echo "  clique direito na área de trabalho → Entrar no modo de edição"
    echo "  → Adicionar widgets → procure por \"GitMctavish\""
fi

# O widget depende do gh autenticado; avisa, mas não impede a instalação.
if [ ! -x /usr/bin/gh ]; then
    echo
    echo "Aviso: o GitHub CLI não está em /usr/bin/gh. Instale com: sudo pacman -S github-cli"
elif ! /usr/bin/gh auth status >/dev/null 2>&1; then
    echo
    echo "Aviso: o gh não está autenticado. Rode: gh auth login"
fi
