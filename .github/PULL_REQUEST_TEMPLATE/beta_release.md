<!--
Promoção beta -> main (mantenedor). Integrado com SQUASH.
TÍTULO = commit que define a versão estável; use o tipo da mudança mais relevante (feat, fix…).
Mudança incompatível: "BREAKING CHANGE: <descrição>" no fim desta descrição.
-->

## Versão

- Última pré-release testada: `X.Y.Z-beta.N`
- Versão estável esperada: `X.Y.Z`

## O que está incluído

- #

## Validação

- [ ] Instalação a partir do ZIP da pré-release
- [ ] Um ciclo completo: foco, alerta, pausa e retorno
- [ ] Workflow **Testes** verde na `beta`

## Depois do merge

- [ ] Conferir a release publicada, o ZIP e o SHA-256
- [ ] Integrar a `main` de volta na `beta`
