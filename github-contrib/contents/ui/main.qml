import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Sem o fundo padrão do Plasma: só os quadrados sobre o papel de parede.
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    property var weeks: []
    property int total: 0
    property string login: ""
    property string errorText: ""
    // Commits por dia e repositório: { "2026-12-20": { "dono/repo": 3 } }
    property var reposByDay: ({})
    // Data de hoje ("2026-12-20"), atualizada a cada busca.
    property string today: ""
    // Rótulos de mês e de dia da semana. Desligados: só o gráfico.
    property bool showLabels: false
    property var monthLabels: []   // [{ index: coluna da semana, text: "dez." }]

    // Caminho do script dentro do pacote. Chamado via sh porque a instalação
    // pode perder o bit de execução.
    function scriptCommand(name) {
        const path = decodeURIComponent(Qt.resolvedUrl("../code/" + name).toString().replace(/^file:\/\//, ""));
        return "sh '" + path.replace(/'/g, "'\\''") + "'";
    }
    readonly property string fetchCommand: scriptCommand("fetch.sh")
    readonly property string reposCommand: scriptCommand("repos.sh")

    // Tema escuro = texto claro.
    readonly property bool darkTheme: Kirigami.Theme.textColor.hslLightness > 0.5
    readonly property var palette: darkTheme
        ? ["#0e4429", "#006d32", "#26a641", "#39d353"]
        : ["#9be9a8", "#40c463", "#30a14e", "#216e39"]
    // Dias sem contribuição: preto profundo no tema escuro.
    readonly property color emptyColor: darkTheme ? "#06080a" : "#ebedf0"

    // Dias que ainda não chegaram (resto da semana atual).
    // Cinza derivado da cor do texto, para funcionar em tema claro e escuro.
    readonly property color futureColor: Qt.alpha(Kirigami.Theme.textColor, 0.25)

    function levelColor(level) {
        switch (level) {
        case "FUTURE": return futureColor;
        case "FIRST_QUARTILE": return palette[0];
        case "SECOND_QUARTILE": return palette[1];
        case "THIRD_QUARTILE": return palette[2];
        case "FOURTH_QUARTILE": return palette[3];
        default: return emptyColor;
        }
    }

    // "2026-12-20" -> Date local (sem passar por UTC, para não trocar o dia).
    function toDate(iso) {
        const p = iso.split("-");
        return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
    }

    // A API só devolve até hoje. Completa a semana atual com os dias futuros.
    function addFutureDays(w) {
        if (w.length === 0)
            return;
        const days = w[w.length - 1].contributionDays;
        if (days.length === 0)
            return;
        const last = days[days.length - 1];
        const date = toDate(last.date);
        for (let weekday = last.weekday + 1; weekday <= 6; weekday++) {
            date.setDate(date.getDate() + 1);
            days.push({
                date: date.getFullYear() + "-" + String(date.getMonth() + 1).padStart(2, "0")
                      + "-" + String(date.getDate()).padStart(2, "0"),
                weekday: weekday,
                contributionCount: 0,
                contributionLevel: "FUTURE"
            });
        }
    }

    function todayIso() {
        const d = new Date();
        return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0")
               + "-" + String(d.getDate()).padStart(2, "0");
    }

    function countText(n) {
        return n === 0 ? "Nenhuma contribuição"
             : n === 1 ? "1 contribuição"
             : n + " contribuições";
    }

    // Um rótulo na primeira semana de cada mês.
    function computeMonthLabels(w) {
        const labels = [];
        let last = -1;
        for (let i = 0; i < w.length; i++) {
            const days = w[i].contributionDays;
            if (days.length === 0)
                continue;
            const month = toDate(days[0].date).getMonth();
            if (month !== last) {
                // Pula o mês cortado na primeira coluna se o próximo vem logo em seguida.
                if (last !== -1 || days.length === 7)
                    labels.push({ index: i, text: Qt.locale().monthName(month, Locale.ShortFormat) });
                last = month;
            }
        }
        return labels;
    }

    function parse(stdout) {
        today = todayIso();
        if (!stdout || !stdout.trim()) {
            errorText = "Sem dados. Confira: gh auth status";
            return;
        }
        try {
            const viewer = JSON.parse(stdout).data.viewer;
            const calendar = viewer.contributionsCollection.contributionCalendar;
            login = viewer.login;
            total = calendar.totalContributions;
            monthLabels = computeMonthLabels(calendar.weeks);
            addFutureDays(calendar.weeks);
            weeks = calendar.weeks;
            errorText = "";
        } catch (e) {
            errorText = "Resposta inválida do GitHub";
        }
    }

    // Saída do repos.sh: uma linha por commit, "<data/hora>\t<dono/repo>".
    // O dia é o da data do próprio commit (os 10 primeiros caracteres).
    function parseRepos(stdout) {
        if (!stdout)
            return;
        const map = {};
        for (const line of stdout.split("\n")) {
            const tab = line.indexOf("\t");
            if (tab < 10)
                continue;
            const date = line.substring(0, 10);
            const repo = line.substring(tab + 1).trim();
            if (!map[date])
                map[date] = {};
            map[date][repo] = (map[date][repo] || 0) + 1;
        }
        reposByDay = map;
    }

    // Texto do tooltip: a data e, embaixo, os repositórios com commits no dia.
    function dayDetails(iso) {
        let text = toDate(iso).toLocaleDateString(Qt.locale(), Locale.LongFormat);
        const repos = reposByDay[iso];
        if (!repos)
            return text;
        const names = Object.keys(repos).sort((a, b) => repos[b] - repos[a]);
        const prefix = login + "/";
        for (const name of names.slice(0, 6)) {
            // Esconde o dono quando o repositório é do próprio usuário.
            const label = name.startsWith(prefix) ? name.substring(prefix.length) : name;
            text += "\n" + label + ": " + repos[name] + (repos[name] === 1 ? " commit" : " commits");
        }
        if (names.length > 6)
            text += "\n+ " + (names.length - 6) + " repositórios";
        return text;
    }

    function refresh() {
        executable.connectSource(fetchCommand);
        // Mais lento (busca de commits); chega depois e completa os tooltips.
        executable.connectSource(reposCommand);
    }

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source === root.reposCommand)
                root.parseRepos(data["stdout"]);
            else
                root.parse(data["stdout"]);
        }
    }

    Timer {
        interval: 30 * 60 * 1000  // atualiza a cada 30 minutos
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // Na área de trabalho mostra direto o conteúdo completo, não um ícone.
    preferredRepresentation: fullRepresentation

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14
        Layout.minimumHeight: Kirigami.Units.gridUnit * 6
        Layout.preferredWidth: Kirigami.Units.gridUnit * 44
        Layout.preferredHeight: Kirigami.Units.gridUnit * 10

        TextMetrics {
            id: labelMetrics
            font: Kirigami.Theme.smallFont
            text: "qua."
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            Item {
                id: chart
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.weeks.length > 0

                readonly property real leftWidth: root.showLabels ? labelMetrics.width + Kirigami.Units.smallSpacing : 0
                readonly property real topHeight: root.showLabels ? labelMetrics.height + Kirigami.Units.smallSpacing : 0

                // Grade de quadrados perfeitos que ocupa a altura toda. O lado do
                // quadrado vem da altura (7 linhas); se as 53 semanas não cabem na
                // largura, mostra só as semanas mais recentes que cabem.
                Item {
                    id: area

                    readonly property real availableWidth: chart.width - chart.leftWidth
                    readonly property real availableHeight: chart.height - chart.topHeight
                    readonly property int step: Math.max(2, Math.floor(Math.min(availableHeight / 7,
                                                                                 availableWidth)))
                    readonly property int columns: Math.max(1, Math.min(root.weeks.length,
                                                                        Math.floor(availableWidth / step)))
                    // Quantas semanas antigas ficaram de fora.
                    readonly property int offset: root.weeks.length - columns
                    readonly property int stepX: step
                    readonly property int stepY: step
                    readonly property int gap: Math.max(1, Math.round(step * 0.15))

                    width: columns * step - gap
                    height: 7 * step - gap
                    x: chart.leftWidth + Math.round((availableWidth - width) / 2)
                    y: chart.topHeight + Math.round((availableHeight - height) / 2)

                    function px(column) { return column * step; }
                    function py(row) { return row * step; }

                    Repeater {
                        model: root.weeks.slice(area.offset)

                        Item {
                            id: week
                            required property var modelData
                            required property int index
                            x: area.px(index)
                            width: Math.max(1, area.px(index + 1) - x - area.gap)
                            height: area.height

                            Repeater {
                                model: week.modelData.contributionDays

                                PlasmaCore.ToolTipArea {
                                    id: day
                                    required property var modelData
                                    // A primeira e a última semana vêm incompletas:
                                    // a linha é o dia da semana (0 = domingo).
                                    y: area.py(modelData.weekday)
                                    width: week.width
                                    height: Math.max(1, area.py(modelData.weekday + 1) - y - area.gap)
                                    mainText: modelData.contributionLevel === "FUTURE" ? "Dia futuro"
                                              : root.countText(modelData.contributionCount)
                                    subText: root.dayDetails(modelData.date)

                                    readonly property color baseColor: root.levelColor(modelData.contributionLevel)
                                    // Efeito de vidro só nos dias com contribuição.
                                    readonly property bool glass: modelData.contributionCount > 0
                                    readonly property real corner: Math.max(1, Math.round(Math.min(width, height) * 0.18))

                                    // Corpo: no vidro, degradê do tom claro (topo) ao escuro (base).
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: day.corner
                                        color: day.baseColor
                                        gradient: day.glass ? glassBody : null

                                        Gradient {
                                            id: glassBody
                                            // Levemente transparente: deixa o fundo aparecer através do vidro.
                                            GradientStop { position: 0.0; color: Qt.alpha(Qt.lighter(day.baseColor, 1.2), 0.8) }
                                            GradientStop { position: 1.0; color: Qt.alpha(Qt.darker(day.baseColor, 1.15), 0.7) }
                                        }
                                    }

                                    // Reflexo suave: brilho que some aos poucos até o meio.
                                    Rectangle {
                                        visible: day.glass
                                        anchors.fill: parent
                                        radius: day.corner
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.22) }
                                            GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.0) }
                                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
                                        }
                                    }

                                    // Borda: fio claro no vidro; contorno forte no dia de hoje.
                                    Rectangle {
                                        readonly property bool isToday: day.modelData.date === root.today
                                        anchors.fill: parent
                                        radius: day.corner
                                        color: "transparent"
                                        visible: isToday || day.glass
                                        border.width: isToday ? Math.max(1, Math.round(area.step * 0.1)) : 1
                                        border.color: isToday ? Kirigami.Theme.textColor : Qt.rgba(1, 1, 1, 0.3)
                                    }
                                }
                            }
                        }
                    }
                }

                // Meses em cima. Se a grade está estreita, mostra um a cada N.
                Repeater {
                    model: root.showLabels ? root.monthLabels : []

                    PlasmaComponents.Label {
                        required property var modelData
                        required property int index
                        readonly property int stride: Math.max(1, Math.ceil((labelMetrics.width + Kirigami.Units.smallSpacing) / (area.stepX * 4.3)))
                        x: area.x + area.px(modelData.index - area.offset)
                        visible: index % stride === 0 && modelData.index >= area.offset
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        text: modelData.text
                    }
                }

                // Seg / Qua / Sex na lateral.
                Repeater {
                    model: root.showLabels ? [1, 3, 5] : []

                    PlasmaComponents.Label {
                        required property int modelData
                        y: area.y + area.py(modelData) + (area.stepY - area.gap - height) / 2
                        width: labelMetrics.width
                        visible: area.stepY >= height * 0.8
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        text: Qt.locale().dayName(modelData, Locale.ShortFormat)
                    }
                }
            }

            // Só aparece enquanto não há gráfico (carregando ou erro).
            PlasmaComponents.Label {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.weeks.length === 0
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.WordWrap
                text: root.errorText !== "" ? root.errorText : "Carregando…"
            }
        }
    }
}
