# Guia de uso

## A técnica

1. Escolha uma tarefa e inicie um **foco** (25 min).
2. Quando o Pomi avisar, faça uma **pausa** (5 min).
3. Depois de quatro focos, faça uma **pausa longa** (15 min).

Cada tomate abaixo do tempo é um foco do ciclo: os cheios já foram concluídos. Todos os tempos e o tamanho do ciclo
mudam em **Ajustes > Timer**.

## No dia a dia

- **Ajuste rápido:** com o timer parado, gire a borda do círculo (no Anel e no Relógio), role sobre a janela ou use <kbd>↑</kbd> e <kbd>↓</kbd>.
- **Mais um pouco:** com o timer em andamento, <kbd>↑</kbd> soma 1 minuto.
- **Pouco espaço:** <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>M</kbd> reduz a janela; combine com <kbd>⌘</kbd> <kbd>T</kbd> para mantê-la sempre visível.
- **Sem as mãos:** ative o início automático de pausas e focos em **Ajustes > Timer**.
- **Janela fechada:** o timer continua, e a barra de menus mostra o tempo.

## Perguntas frequentes

### O macOS não deixa abrir o app

O Pomi não é notarizado pela Apple. Tente abrir uma vez, vá em **Ajustes do Sistema > Privacidade e Segurança** e
clique em **Abrir Mesmo Assim**.

### A notificação não aparece

1. Em **Ajustes > Alertas** do Pomi, veja se **Notificação do macOS** está ativa.
2. Em **Ajustes do Sistema > Notificações > Pomi**, permita os avisos.
3. Se um modo Foco do macOS estiver ativo, inclua o Pomi nos apps permitidos. O som e a janela à frente funcionam mesmo assim.

### O que acontece se o Mac dormir?

O tempo continua contando. Se a fase terminar durante o repouso, o alerta vem assim que o Mac acordar.

### Pular um foco conta no histórico?

Não. Só entram focos concluídos.

### Fechei o app com o timer rodando

Encerrar o Pomi descarta a fase em andamento. Ajustes e histórico são mantidos.

### Como o Pomi se atualiza?

Ao abrir e uma vez por dia, ele procura uma versão estável nova no GitHub, baixa e instala quando você encerra o app.
Para não esperar, use **Pomi > Verificar Atualizações…** e escolha **Reiniciar**. Para desligar, vá em **Ajustes > Timer**.

A busca automática existe a partir da versão 1.2.0; quem usa uma anterior precisa baixar essa à mão.

### Como apago tudo?

Encerre o app, mova-o para o Lixo e rode:

```sh
defaults delete local.pomi.Pomi
```

Não resolveu? Veja [onde pedir ajuda](../SUPPORT.md).
