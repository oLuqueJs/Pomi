# Contribuindo com o Pomi

Código, paletas, visualizações, relatos de bugs e ideias são bem-vindos. Ao contribuir, você concorda
que seu código seja licenciado sob a [GPL-3.0](LICENSE).

## Ambiente

macOS 15 ou superior e Swift 6 (Command Line Tools ou Xcode).

```sh
scripts/test.sh               # testes
scripts/bundle-app.sh debug   # monta .build/Pomi.app
scripts/assets.sh             # regenera o ícone e as imagens do README
```

No build de debug, `POMI_DEMO=5` inicia com 5 s restantes, sem ler nem gravar seus dados, e
`POMI_SNAPSHOT=/pasta` salva as telas em PNG.

## Branches

- **`beta`**: recebe toda mudança primeiro. Cada merge pode publicar uma pré-release (`1.2.0-beta.1`).
- **`main`**: estável. Só recebe a promoção da `beta` e correções urgentes.

Crie `<tipo>/<descrição-curta>` a partir da `beta` e abra o PR para a `beta`. O merge é **squash**, com o
workflow **Testes** verde; o título do PR vira o commit. Depois de cada merge na `main`, ela volta para a `beta`.

O PR de promoção usa um template próprio:
`https://github.com/oLuqueJs/Pomi/compare/main...beta?template=beta_release.md&expand=1`

## Commits e versões

[Conventional Commits](https://www.conventionalcommits.org/pt-br/), em português. O semantic-release lê os
commits, cria a tag e publica a release com o app para download.

| Commit | Versão |
| --- | --- |
| `BREAKING CHANGE:` no corpo (qualquer tipo) | major |
| `feat` | minor |
| `fix`, `chore` | patch |
| `docs`, `ci`, `refactor`, `test`, `perf`, `style`, `build` | sem release |

O `!` depois do tipo não é reconhecido. Nunca crie tags ou releases à mão.

## Regras de código

- Lógica em `Sources/PomiCore`, sem interface e com testes; SwiftUI e AppKit em `Sources/Pomi`.
- Sem dependências externas no app.
- Desempenho é requisito: em regime, um despertar por segundo. Quadros contínuos só durante transições.
- Respeite **Reduzir movimento** e dê rótulo de acessibilidade a todo controle.
- Interface e documentação em português do Brasil; identificadores em inglês.

### Nova paleta

Acrescente em `Theme.all` (`Sources/PomiCore/Theme.swift`). Os testes exigem contraste de 4,5:1 para o texto
e 3:1 para as cores de fase.

### Nova visualização

Acrescente um caso em `VizStyle` e a forma em `VizShape` (`Sources/Pomi/Viz.swift`): uma função do nível
(0 a 1) para um `Path`. O posicionamento fica em `stage`, em `TimerView.swift`.

## Primeira contribuição?

Paletas são um ótimo começo: uma linha de código e os testes conferem o contraste. Para mudanças grandes, abra uma
issue antes, para combinarmos o caminho.

1. Faça um fork e crie a branch a partir da `beta`.
2. Faça a menor mudança que resolve o problema e rode `scripts/test.sh`.
3. Abra o PR para a `beta` e preencha o template.

## Mais

- [Arquitetura](docs/ARQUITETURA.md): como o app funciona e por quê
- [Código de conduta](CODE_OF_CONDUCT.md)
- [Segurança](SECURITY.md): vulnerabilidades não vão em issues públicas
