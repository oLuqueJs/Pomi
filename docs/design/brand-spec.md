# Identidade do Pomi

Funcional e mínimo. A referência é o timer de cozinha: um mostrador em que se dá corda e que volta ao zero.

## Princípios

1. **O que resta é traço cheio; o que passou vira marca de minuto.** Vale para todas as visualizações.
2. **Uma composição só:** fase no alto, mostrador ao centro, ação embaixo. Trocar de visualização não move o resto.
3. **Movimento quer dizer algo.** Pausar afina o traço, o alarme faz o mostrador tocar. Nada se mexe só para enfeitar.
4. **Peças do macOS primeiro.** SF Symbols e controles nativos; desenho próprio só no mostrador e no tomate.
5. **O detalhe da casa** é girar a borda do círculo para escolher os minutos.

## Cores

| Papel | Claro | Escuro |
| --- | --- | --- |
| Fundo | `#FAFAFA` | `#0E0E0E` |
| Tinta e destaque | `#141414` | `#F4F4F4` |
| Superfície ao passar o mouse | tinta a 8% | tinta a 8% |
| Marcas de minuto | tinta a 34% | tinta a 34% |
| Texto secundário | tinta a 58% ou mais | tinta a 58% ou mais |

O padrão é monocromático. Cor só entra pelas paletas escolhidas por quem usa.

## Tipografia

| Uso | Estilo |
| --- | --- |
| Números | SF Pro Semibold, ou a fonte escolhida |
| Fase e ação | SF Pro 13, Medium e Semibold |
| Miniaturas e mostrador | SF Pro 11 |

## Medidas

Margem de 32 pt, botão principal de 112 × 36, ícones de 28 ou 36, cantos de 8 nas miniaturas.
Transições de 0,2 a 0,5 s, sem quique.

## Marca

Tomate com cabo torto e quatro sépalas; a fatia apagada é o tempo gasto. Fonte única: `TomatoMark.swift`.
