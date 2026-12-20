# Plano: widget de contribuições do GitHub para KDE Plasma

Widget (plasmoid) que mostra os quadradinhos verdes do GitHub na área de trabalho.

* **Ambiente:** KDE Plasma 6 (6.8.4), Wayland, Manjaro
* **Linguagem:** QML + JavaScript
* **Fonte de dados:**`gh api graphql` (GitHub CLI já instalado e autenticado)

---

## Arquitetura

```
main.qml (Timer 1h)  ──►  contents/code/fetch.sh  ──►  gh api graphql
        ▲                        │
        │                        ├──►  ~/.cache/gh-contrib.json (cache)
        └──── JSON no stdout ────┘
```

O widget dispara o script, que fica dentro do próprio pacote. O script atualiza o cache e imprime o JSON; se a busca falhar (offline), imprime o cache antigo. Assim o widget não depende de systemd nem de `~/.local/bin` e instala sozinho.

---

## Fase 0: Preparar o ambiente

```bash
sudo pacman -S plasma-sdk   # traz o plasmoidviewer
gh auth status              # confirmar login
```

Estrutura do projeto:

```
github-contrib/
├── metadata.json
└── contents/
    ├── code/
    │   └── fetch.sh
    └── ui/
        └── main.qml
```

## Fase 1: Fonte de dados ✅

1. Script `contents/code/fetch.sh` que roda a query GraphQL, grava em `~/.cache/gh-contrib.json` (em arquivo temporário e depois `mv`, para nunca ler arquivo pela metade) e imprime o JSON. Se a busca falhar, imprime o cache antigo.
2. Query: `viewer { contributionsCollection { contributionCalendar } }` com `totalContributions` e `weeks.contributionDays { date weekday contributionCount contributionLevel }`.
3. Validar: `sh github-contrib/contents/code/fetch.sh | head -c 300`.
4. Atualização periódica: o próprio widget dispara o script (Fase 3). Sem timer do systemd.

**Pronto quando:** o JSON existe e tem \~53 semanas (a primeira e a última podem ter menos de 7 dias).

## Fase 2: Esqueleto do plasmoid ✅

1. `metadata.json` com `KPlugin` (Id, Name, Version), `KPackageStructure: "Plasma/Applet"` e `"X-Plasma-API-Minimum-Version": "6.0"` (sem essa chave o Plasma 6 não carrega o widget).
2. `main.qml` com um `PlasmoidItem` e um texto "olá" para testar.
3. Testar sem instalar:

```bash
plasmoidviewer -a ./github-contrib
```

**Pronto quando:** a janela do plasmoidviewer abre mostrando o texto.

## Fase 3: Ler o JSON no QML ✅

1. Usar `Plasma5Support.DataSource` com `engine: "executable"` rodando `sh "<caminho>/fetch.sh"`. O caminho vem de `Qt.resolvedUrl("../code/fetch.sh")` sem o prefixo `file://`; chamar via `sh` porque a instalação pode perder o bit de execução.
2. No `onNewData`, pegar `data["stdout"]`, fazer `JSON.parse` e guardar em uma propriedade (`property var weeks`). Se o stdout vier vazio, mostrar uma mensagem ("sem dados; confira `gh auth status`").
3. Chamar `disconnectSource(source)` ao final.
4. Um `Timer` de 1h (ou 5 min no começo para testar) que reconecta a fonte.

**Pronto quando:** o total de contribuições aparece como texto no widget.

## Fase 4: Desenhar os quadradinhos ✅

1. `Row` de colunas (uma por semana), cada coluna um `Column` de 7 `Rectangle`. Alternativa: um `GridLayout` com `rows: 7` e `flow: GridLayout.TopToBottom`.
2. Cor de cada quadrado: mapear `contributionLevel` (`NONE`, `FIRST_QUARTILE`, `SECOND_QUARTILE`, `THIRD_QUARTILE`, `FOURTH_QUARTILE`) para uma paleta própria de 5 tons. Não usar o campo `color` da API: ele devolve sempre a paleta do tema claro.
3. Tamanho do quadrado \~11px com 3px de espaçamento, `radius: 2`.
4. `NONE` usa uma cor de "vazio" derivada do tema (texto com baixa opacidade), para funcionar em claro e escuro.
5. Posicionar cada quadrado na linha do seu `weekday` (0 = domingo), porque a primeira e a última semana vêm incompletas.

**Pronto quando:** o gráfico fica igual ao do perfil do GitHub.

## Fase 5: Interação e acabamento ✅

* **Só o gráfico:** sem rodapé e sem texto. Quadrados sempre perfeitos, com o lado calculado pela altura do widget (7 linhas). Se as 53 semanas não cabem na largura, mostra só as semanas mais recentes que cabem.
* **Tooltip** ao passar o mouse: data, número de contribuições e repositórios com commits no dia (`PlasmaCore.ToolTipArea`, que já detecta o hover sozinho).
* **Repositórios por dia:** `contents/code/repos.sh` usa a busca de commits (`search/commits`), porque a `contributionsCollection` esconde os repositórios privados como "contribuições restritas". Cache por semana em `~/.cache/gh-contrib-repos/`.
* **Visual:** quadrados verdes com efeito de vidro (transparência leve, brilho suave no topo) e sem o fundo padrão do Plasma (`Plasmoid.backgroundHints: NoBackground`).
* **Dias sem contribuição:** preto profundo (`#06080a`) no tema escuro, `#ebedf0` no claro.
* **Rótulos** de mês e de dia (Seg/Qua/Sex): implementados, mas desligados (`showLabels: false` em `main.qml`).
* **Texto de estado:** "Carregando…" ou a mensagem de erro aparecem só enquanto não há gráfico.

## Fase 6: Configuração (opcional)

* Intervalo de atualização.
* Esquema de cores (verde padrão, outras cores).
* Mostrar/ocultar rótulos e rodapé.
* Página de configuração via `contents/config/main.xml` e `contents/ui/configGeneral.qml`.

## Fase 7: Instalar e usar

```bash
kpackagetool6 -t Plasma/Applet -i ./github-contrib    # instalar
kpackagetool6 -t Plasma/Applet -u ./github-contrib    # atualizar
```

Depois: clique direito na área de trabalho → **Adicionar widgets** → procurar "GitHub".

Para ver erros em tempo real: `journalctl --user -f` ou rodar `plasmoidviewer` no terminal.

## Fase 8: Publicar (opcional)

* Repositório no GitHub com README e screenshot.
* Publicar na KDE Store (store.kde.org) como "Plasma Widget".

---

## Armadilhas conhecidas

* **Wayland:** widgets de desktop do Plasma funcionam normalmente; o problema é só de apps externos (como Conky).
* **`gh` fora do PATH do widget:** usar o caminho completo (`/usr/bin/gh`) no script.
* **Ler arquivo local no QML:** `XMLHttpRequest` em `file://` é bloqueado por padrão no Qt 6; por isso a leitura passa pelo `DataSource`.
* **Token:** o `gh api` usa o login do `gh`; não coloque tokens no código do widget.
* **Rate limit:** 1 chamada por hora é irrelevante, mas não faça polling agressivo.
* **Plasma 5 vs 6:** muitos tutoriais antigos usam `plasma5support` com nomes diferentes ou `kpackagetool5`; siga a doc do Plasma 6.

## Referências

* Doc de widgets do Plasma: https://develop.kde.org/docs/plasma/widget/
* GitHub GraphQL (contributionCalendar): https://docs.github.com/en/graphql
