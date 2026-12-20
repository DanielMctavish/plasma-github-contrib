#!/bin/sh
# Lista os commits do último ano do usuário logado no gh, um por linha:
#   <data/hora do commit em UTC><TAB><dono/repositório>
#
# Usa a busca de commits, que enxerga também os repositórios privados do
# usuário. O resultado fica em cache por semana em ~/.cache/gh-contrib-repos/;
# só as duas semanas mais recentes são buscadas de novo a cada execução, o
# resto vem do cache. A primeira execução leva alguns minutos, por causa do
# limite de 30 buscas por minuto da API.

GH=/usr/bin/gh
DIR="${XDG_CACHE_HOME:-$HOME/.cache}/gh-contrib-repos"
WEEKS=53

mkdir -p "$DIR"

# Se outra execução ainda está buscando (a primeira leva minutos), não começa
# outra por cima: só devolve o que já está em cache.
exec 9> "$DIR/.lock"
if ! flock -n 9; then
    cat "$DIR"/*.tsv 2>/dev/null
    exit 0
fi

LOGIN="$($GH api user --jq .login 2>/dev/null)"

if [ -n "$LOGIN" ]; then
    # Domingo da semana atual.
    SUNDAY="$(date -d "-$(date +%w) days" +%F)"

    k=0
    while [ "$k" -lt "$WEEKS" ]; do
        START="$(date -d "$SUNDAY -$((k * 7)) days" +%F)"
        END="$(date -d "$START +6 days" +%F)"
        FILE="$DIR/$START.tsv"

        # Semanas antigas não mudam: só busca o que falta e as duas mais recentes.
        if [ "$k" -le 1 ] || [ ! -f "$FILE" ]; then
            TMP="$FILE.tmp.$$"
            if $GH api --paginate \
                "search/commits?q=author:$LOGIN+author-date:$START..$END&per_page=100" \
                --jq '.items[] | [.commit.author.date, .repository.full_name] | @tsv' \
                > "$TMP" 2>/dev/null; then
                mv "$TMP" "$FILE"
            else
                rm -f "$TMP"
            fi
            # Respeita o limite de buscas por minuto.
            sleep 3
        fi
        k=$((k + 1))
    done

    # Apaga semanas que já saíram do gráfico.
    find "$DIR" -name '*.tsv' -mtime +400 -delete 2>/dev/null
fi

cat "$DIR"/*.tsv 2>/dev/null
exit 0
