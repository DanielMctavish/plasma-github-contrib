# GitHub Contributions para KDE Plasma 6

Widget (plasmoid) que mostra o gráfico de contribuições do GitHub na área de trabalho.

![Widget mostrando o gráfico de contribuições](screenshot.png)

- Só o gráfico, sem texto: quadrados sempre perfeitos, dimensionados pela altura do widget.
- Se o ano inteiro não cabe na largura, mostra as semanas mais recentes que cabem.
- Dia atual com contorno claro; dias futuros da semana em cinza.
- Tooltip com a data e o número de contribuições de cada dia.
- Atualiza ao iniciar e a cada hora; offline, mostra o último resultado em cache.

## Requisitos

- KDE Plasma 6
- [GitHub CLI](https://cli.github.com/) (`gh`) instalado em `/usr/bin/gh` e autenticado (`gh auth login`)

O widget usa o login do `gh`; nenhum token fica guardado nele.

## Instalar

```bash
git clone https://github.com/DanielMctavish/plasma-github-contrib.git
cd plasma-github-contrib
kpackagetool6 -t Plasma/Applet -i ./github-contrib
```

Depois: clique direito na área de trabalho → **Adicionar widgets** → procurar "GitHub".

Para atualizar uma instalação existente:

```bash
kpackagetool6 -t Plasma/Applet -u ./github-contrib
```

## Desenvolver

```bash
sudo pacman -S plasma-sdk            # traz o plasmoidviewer
plasmoidviewer -a ./github-contrib   # testa sem instalar
```

- `github-contrib/contents/code/fetch.sh` busca os dados com `gh api graphql` e grava o cache em `~/.cache/gh-contrib.json`.
- `github-contrib/contents/ui/main.qml` roda o script e desenha a grade.

O histórico das decisões está em [Plan.md](Plan.md).
