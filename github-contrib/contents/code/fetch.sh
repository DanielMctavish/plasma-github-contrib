#!/bin/sh
# Busca o calendário de contribuições do usuário logado no gh, atualiza o
# cache e imprime o JSON. Se a busca falhar (offline, gh deslogado), imprime
# o cache antigo; sem cache, sai com erro e sem saída.

CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/gh-contrib.json"
TMP="$CACHE.tmp.$$"

QUERY='query {
  viewer {
    login
    contributionsCollection {
      contributionCalendar {
        totalContributions
        weeks {
          contributionDays { date weekday contributionCount contributionLevel }
        }
      }
    }
  }
}'

mkdir -p "$(dirname "$CACHE")"

# Grava em arquivo temporário e só depois move, para o cache nunca ficar pela metade.
if /usr/bin/gh api graphql -f query="$QUERY" > "$TMP" 2>/dev/null && [ -s "$TMP" ]; then
    mv "$TMP" "$CACHE"
else
    rm -f "$TMP"
fi

[ -f "$CACHE" ] && cat "$CACHE"
