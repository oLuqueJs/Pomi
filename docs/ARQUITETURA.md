# Arquitetura

O Pomi tem dois módulos. O núcleo não conhece interface nem relógio, o que o torna simples de testar.

```mermaid
flowchart LR
  subgraph Pomi["Pomi (app)"]
    Views["Views SwiftUI"] --> Model["AppModel"]
    Model --> Motion["Motion"]
    Model --> Notifier["Notifier"]
    Views --> Viz["VizShape"]
    Views --> Digits["DigitRow (Core Animation)"]
  end
  subgraph Core["PomiCore"]
    Engine
    Settings
    History
    Theme
  end
  Model --> Engine
  Model --> Settings
  Model --> History
  Views --> Theme
```

## Decisões

### O tempo é um instante final, não um contador

`Engine` guarda quando a fase termina e recebe o "agora" de fora. Nada se acumula, então não há atraso. O relógio é o
`CLOCK_MONOTONIC_RAW`: segue durante o repouso e ignora mudanças de hora e fuso.

### Um despertar por segundo

Um único `Task` dorme até a próxima virada do dígito. Numa sessão de 25 minutos, o avanço da visualização em um segundo
é menor que um pixel, então ela pega carona nesse mesmo despertar. Sessões curtas usam passos proporcionais.

### Animação como função do tempo

`Motion` calcula posição, espessura e o toque do alarme a partir do instante da última ação. A taxa cheia da tela só é usada
enquanto há movimento, por no máximo 1,9 s.

### Dígitos em Core Animation

`contentTransition(.numericText)` desfoca o texto na CPU a cada quadro; com números grandes, isso dominava o consumo.
`DigitRow` rasteriza cada glifo uma vez e anima só posição e opacidade, no servidor de renderização.

### Leituras isoladas

Com `@Observable`, quem lê `clock` é refeito a cada segundo. Por isso o relógio vive em views mínimas. Lido direto na
cena, ele fazia o SwiftUI remontar todos os menus.

### Atualização sem interromper

`Updater` consulta `releases/latest`, baixa o ZIP e confere origem, SHA-256, assinatura, identificador e versão. O pacote
fica preparado no mesmo volume e substitui o app em `applicationWillTerminate`, de forma atômica. A versão completa vem da
chave `PomiVersion`, gravada por `package-app.sh`; sem ela (build local), o app não se atualiza.

### Compila sem o Xcode

No SDK 27, `@State` é uma macro cujo plugin só acompanha o Xcode. O alias `@Local` usa o property wrapper original.

## Medindo o consumo

```sh
POMI_DEMO=1100 .build/Pomi.app/Contents/MacOS/Pomi &   # build de debug, janela imune ao mouse
ps -o cputime= -p $!                                   # compare duas leituras
```
