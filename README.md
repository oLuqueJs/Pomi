<div align="center">
  <img src="docs/images/icone.png" alt="Ícone do Pomi: um tomate branco com uma fatia apagada, como um timer" width="168" />
  <h1>Pomi</h1>
  <p><strong>Um pomodoro que some enquanto você trabalha.</strong><br />Nativo para macOS, em preto e branco.</p>
</div>

<div align="center">
  <a href="https://github.com/oLuqueJs/Pomi/releases/latest"><img alt="Versão" src="https://img.shields.io/github/v/release/oLuqueJs/Pomi?style=for-the-badge&amp;label=vers%C3%A3o&amp;labelColor=000000&amp;color=000000&amp;logo=github&amp;logoColor=white" /></a>
  <a href="https://github.com/oLuqueJs/Pomi/actions/workflows/ci-release.yml"><img alt="Status da publicação" src="https://img.shields.io/github/actions/workflow/status/oLuqueJs/Pomi/ci-release.yml?branch=main&amp;style=for-the-badge&amp;label=build&amp;labelColor=000000&amp;color=000000&amp;logo=githubactions&amp;logoColor=white" /></a>
  <img alt="macOS 15 ou superior" src="https://img.shields.io/badge/macOS-15%2B-000000?style=for-the-badge&amp;logo=apple&amp;logoColor=white" />
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-000000?style=for-the-badge&amp;logo=swift&amp;logoColor=white" />
  <a href="LICENSE"><img alt="Licença GPL-3.0" src="https://img.shields.io/badge/licen%C3%A7a-GPL--3.0-000000?style=for-the-badge" /></a>
</div>

<br />

<p align="center">
  <a href="https://github.com/oLuqueJs/Pomi/releases/latest"><strong>Baixar para macOS</strong></a> ·
  <a href="#visualizações">Visualizações</a> ·
  <a href="#atalhos">Atalhos</a> ·
  <a href="#desenvolvimento">Desenvolvimento</a>
</p>

<p align="center">
  <img src="docs/images/sessao.gif" alt="Uma sessão de 25 minutos acelerada nas visualizações Anel, Tomate e Minutos" width="100%" />
  <br />
  <sub>25 minutos em seis segundos: Anel, Tomate e Minutos, este na paleta Rayo Paradise.</sub>
</p>

## Por que Pomi

- **Dê corda.** Gire a borda do círculo para escolher os minutos, como num timer de cozinha. O trackpad responde a cada um.
- **Só o tempo.** Com o timer rodando, os controles dão lugar à hora em que ele termina. Passe o mouse e eles voltam.
- **Impossível de perder.** Ao terminar: notificação com botões para iniciar ou pular, som, e a janela vem à frente sem roubar o foco do que você digita.
- **Leve.** Cerca de 2% de um núcleo com o timer rodando, medido num Mac com Apple Silicon. Nenhuma dependência.
- **Seu.** Seis visualizações, 18 paletas, uma personalizada e qualquer fonte instalada no Mac.
- **Sempre atual.** Baixa as versões novas do GitHub, confere o SHA-256 e instala quando você encerra o app. Dá para desligar.
- **Privado.** Sem conta e sem telemetria. A única conexão é a busca por atualizações, e o histórico fica no seu Mac.

## Visualizações

| Anel | Relógio | Minutos |
| :---: | :---: | :---: |
| <img src="docs/images/anel.png" alt="Anel que se recolhe e deixa uma marca por minuto passado" /> | <img src="docs/images/relogio.png" alt="Mostrador de 60 minutos com numeração, no tema Tokyo Night" /> | <img src="docs/images/minutos.png" alt="Um ponto para cada minuto, no tema Gruvbox" /> |
| **Eclipse** | **Linha** | **Tomate** |
| <img src="docs/images/eclipse.png" alt="Disco que mingua como a lua, no tema Catppuccin Mocha" /> | <img src="docs/images/linha.png" alt="Uma linha que encurta sobre uma régua de minutos, no tema Osso" /> | <img src="docs/images/tomate.png" alt="O tomate da marca, que perde uma fatia conforme o tempo passa" /> |

Pressione <kbd>V</kbd> para trocar.

## Paletas e fontes

<img src="docs/images/ajustes.png" alt="Ajustes de aparência, com visualizações e paletas" width="400" align="right" />

O padrão é preto e branco e acompanha o modo claro ou escuro do sistema.

Também inclui Gruvbox, Catppuccin (Mocha e Latte), Nord, Tokyo Night, Rosé Pine (e Dawn), Dracula, Everforest, Solarized, Kanagawa e as próprias: Osso, Cobalto e Rayo Paradise (escura e clara), esta vinda do [RetroX](https://github.com/oLuqueJs/retrox).

Prefere as suas? Escolha **Sua** e defina as cinco cores.

As fontes vão de San Francisco e New York a qualquer outra instalada, com peso e tamanho ajustáveis.

<br clear="right" />

## Instalação

1. Baixe o `Pomi-<versão>-macos-arm64.zip` na [última release](https://github.com/oLuqueJs/Pomi/releases/latest). Requer macOS 15 ou superior e Apple Silicon.
2. Descompacte e mova o `Pomi.app` para **Aplicativos**.
3. Abra o app. Ele não é notarizado pela Apple, então o macOS bloqueia a primeira abertura: vá em **Ajustes do Sistema > Privacidade e Segurança** e clique em **Abrir Mesmo Assim**.
4. Inicie o primeiro foco e permita as notificações.

Para conferir o download, compare com o `SHA256SUMS.txt` da release:

```sh
shasum -a 256 Pomi-*.zip
```

## Atalhos

| Tecla | Ação |
| --- | --- |
| <kbd>Espaço</kbd> | Iniciar ou pausar |
| <kbd>↑</kbd> <kbd>↓</kbd>, rolagem ou girar o mostrador | Ajustar os minutos com o timer parado |
| <kbd>↑</kbd> | Somar 1 minuto com o timer em andamento |
| <kbd>V</kbd> | Próxima visualização |
| <kbd>⌘</kbd> <kbd>1</kbd> / <kbd>2</kbd> / <kbd>3</kbd> | Foco, pausa, pausa longa |
| <kbd>⌘</kbd> <kbd>R</kbd> | Reiniciar |
| <kbd>⌘</kbd> <kbd>→</kbd> | Pular |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>M</kbd> | Modo compacto |
| <kbd>⌘</kbd> <kbd>T</kbd> | Manter sempre visível |
| <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>P</kbd> | Iniciar ou pausar de qualquer app (ative nos Ajustes) |

## Desenvolvimento

Basta o Swift 6 com as Command Line Tools; o Xcode é opcional.

```sh
git clone https://github.com/oLuqueJs/Pomi.git && cd Pomi
scripts/test.sh
scripts/bundle-app.sh release && open .build/Pomi.app
```

`Sources/PomiCore` tem a lógica, sem interface e testada. `Sources/Pomi` tem o app em SwiftUI e Core Animation.

As versões são publicadas pelo [semantic-release](https://semantic-release.gitbook.io) a partir dos [Conventional Commits](https://www.conventionalcommits.org/pt-br/): pré-releases na `beta`, estáveis na `main`.

## Comunidade

- [Guia de uso](docs/GUIA.md) e perguntas frequentes
- [Como contribuir](CONTRIBUTING.md) a [arquitetura](docs/ARQUITETURA.md) e a [identidade visual](docs/design/brand-spec.md)
- [Relatar um erro, sugerir uma ideia ou propor uma paleta](https://github.com/oLuqueJs/Pomi/issues/new/choose)
- [Código de conduta](CODE_OF_CONDUCT.md), [segurança](SECURITY.md) e [suporte](SUPPORT.md)

## Licença

Copyright © 2027 Otávio Perez Luque.

O Pomi é software livre, distribuído sob a [GNU General Public License v3.0](LICENSE).
