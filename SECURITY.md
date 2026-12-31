# Segurança

## Versões com suporte

Correções de segurança saem na versão estável mais recente. Atualize antes de relatar.

## Como relatar

**Não abra uma issue pública com os detalhes.** Use
[Report a vulnerability](https://github.com/oLuqueJs/Pomi/security/advisories/new). Se o formulário não estiver
disponível, abra uma issue pedindo um canal privado, sem descrever a falha.

Inclua a versão do Pomi e do macOS, os passos para reproduzir e o impacto. Quem relatar recebe crédito na release,
se quiser.

## O que o Pomi acessa

- **Rede:** nada. O app não faz conexões.
- **Dados:** ajustes e histórico ficam nas preferências locais do seu usuário (`local.pomi.Pomi`).
- **Permissões:** notificações e, se você ativar, abertura ao iniciar o Mac. O atalho global não exige Acessibilidade.

## Verificando o download

O app tem assinatura ad hoc e não é notarizado pela Apple. Baixe apenas pelas
[releases oficiais](https://github.com/oLuqueJs/Pomi/releases) e compare com o `SHA256SUMS.txt`:

```sh
shasum -a 256 Pomi-*.zip
```
