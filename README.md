# GitMctavish

Widget (plasmoid) que mostra o gráfico de contribuições do GitHub na área de trabalho.

![Widget mostrando o gráfico de contribuições](screenshot.png)

- Só o gráfico, sem texto: quadrados sempre perfeitos, dimensionados pela altura do widget.
- Se o ano inteiro não cabe na largura, mostra as semanas mais recentes que cabem.
- Dia atual com contorno claro; dias futuros da semana em cinza.
- Tooltip com a data, o número de contribuições e os repositórios com commits naquele dia (inclusive privados).
- Quadrados verdes com efeito de vidro, sem o fundo padrão do Plasma.
- Atualiza ao iniciar e a cada 30 minutos; offline, mostra o último resultado em cache.

## Requisitos

- KDE Plasma 6
- [GitHub CLI](https://cli.github.com/) (`gh`) instalado em `/usr/bin/gh` e autenticado (`gh auth login`)

O widget usa o login do `gh`; nenhum token fica guardado nele.

## Instalar

```bash
git clone https://github.com/DanielMctavish/plasma-github-contrib.git
cd plasma-github-contrib
./install.sh
```

Depois: clique direito na área de trabalho → **Entrar no modo de edição** → **Adicionar widgets** → procurar "GitMctavish".

O mesmo script atualiza uma instalação existente. Para remover:

```bash
./install.sh --remove
```

## Desenvolver

```bash
sudo pacman -S plasma-sdk            # traz o plasmoidviewer
plasmoidviewer -a ./github-contrib   # testa sem instalar
```

- `github-contrib/contents/code/fetch.sh` busca os dados com `gh api graphql` e grava o cache em `~/.cache/gh-contrib.json`.
- `github-contrib/contents/code/repos.sh` busca os commits por repositório (busca de commits da API) e guarda em `~/.cache/gh-contrib-repos/`, uma semana por arquivo. A primeira execução leva alguns minutos por causa do limite de buscas da API; depois só as duas semanas mais recentes são buscadas de novo.
- `github-contrib/contents/ui/main.qml` roda os scripts e desenha a grade.

O histórico das decisões está em [Plan.md](Plan.md).
