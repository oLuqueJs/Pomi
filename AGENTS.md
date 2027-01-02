# Pomi: guia para agentes

Pomodoro nativo para macOS em Swift, com Swift Package Manager e sem dependências no app.

- `Sources/PomiCore`: timer, ajustes, histórico, paletas. Lógica pura, com testes.
- `Sources/Pomi`: SwiftUI, Core Animation, notificações, barra de menus.
- `Tests/PomiCoreTests`: testes do núcleo.

## Regras

1. Siga o [CONTRIBUTING.md](CONTRIBUTING.md): branches, Conventional Commits em português e regras de código.
2. Nunca faça commit ou push direto na `main` ou na `beta`, nem force-push nelas. Merge só com aprovação humana.
3. Nunca crie tags ou releases à mão; o semantic-release cuida disso.
4. Não diga que os testes passaram sem executá-los. Não remova testes para o build passar.
5. Não leia estado que muda a cada segundo (`seconds`, `clock`) em `App.body` ou em views grandes; isole numa view pequena.
6. Não anime texto grande com `numericText` ou desfoque: é rasterizado na CPU a cada quadro. Use `DigitRow`.
7. Use `@Local`, não `@State`: a macro do SDK 27 exige o Xcode completo.
8. Nada clicável do SwiftUI na faixa da barra de título (28 pt): os cliques não chegam. Use o acessório `WindowTools`.
9. Não esconda os botões da janela com transparência: o macOS os desativa.

## Verificação

```sh
scripts/test.sh
scripts/package-app.sh 0.0.0 && scripts/verify-package.sh 0.0.0
git diff --check
```
