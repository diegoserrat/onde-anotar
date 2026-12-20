# Onde Anotar

App de Mac para a Marina Aguiar (planejadora financeira) acompanhar clientes, encontros, planilhas, contatos e presentes.

- **SwiftUI + SwiftData**, macOS 14 ou mais novo.
- Os dados ficam **só no Mac**, dentro do contêiner do app. Não há servidor nem coleta de dados.
- O app usa App Sandbox, com acesso apenas aos arquivos que a usuária escolhe (planilhas anexadas, backup, CSV).

## O que já funciona

| Tela | O que faz |
|---|---|
| Clientes (inicial) | Tabela com nome e nº do cliente, último contato (data, meio, há quantos dias), aniversário, UF, tipo, telefone/e-mail e encontros. Busca, ordenação por coluna e um clique para abrir o cliente. |
| Filtros na barra lateral | Grupos recolhíveis (fechados por padrão): estados com mais clientes, tipo, e "Atenção" (sem contato há 30+ dias, aniversário em 30 dias, sem encontros, arquivados). |
| Arquivo do cliente | "Dados do cliente" recolhido. Planilha (link do Google Sheets ou arquivo anexado). Encontros com anotações. Histórico de contatos com o último em destaque. Presentes com data. |
| Encontro | Só é salvo como feito com **anotações e planilha**. Sem elas, vira rascunho. A contagem de encontros é automática. |
| Aniversários | Próximos aniversários, inclusive de cada pessoa dos casais, com atalho para registrar presente. |
| Presentes | Todos os presentes enviados, com total gasto. |
| Ajustes (⌘,) | Próximo nº de cliente, backup e restauração em JSON, importar clientes de CSV e exportar a lista de clientes em CSV. |

**Número e ID:** o *número do cliente* é a ordem de chegada (26, 30…). Ele é sugerido automaticamente, pode ser editado, nunca se repete e nunca é reaproveitado. Além dele, cada cliente tem um `id` (UUID) interno, gerado no cadastro e que nunca muda. Ele aparece nos dados do cliente.

## Estrutura

```
OndeAnotar/
├─ App/OndeAnotarApp.swift        janela, menu (⌘N novo cliente) e Ajustes
├─ Models/                        Cliente, Pessoa, Encontro, Contato, Presente (SwiftData)
├─ Services/                      numeração, datas, backup, CSV, filtros, dados de exemplo
├─ Views/                         lista, arquivo do cliente, formulários, aniversários, presentes, ajustes
└─ Resources/                     cores da marca (claro e escuro), ícone, fonte Bowlby One SC, PrivacyInfo
```

Os modelos já seguem as regras do iCloud (CloudKit): tudo tem valor padrão, não há atributos únicos e os relacionamentos são opcionais. Para sincronizar entre Macs no futuro, basta ligar a capacidade iCloud.

O projeto usa pastas sincronizadas do Xcode: um arquivo novo dentro de `OndeAnotar/` entra no app sozinho.

## Testar com dados de exemplo

Na versão Debug, abrir o app com o argumento `-demo` usa um banco **em memória** com 5 clientes inventados e não grava nada. No Xcode, vá em *Product → Scheme → Edit Scheme → Run → Arguments* e adicione `-demo`. Com `-abrir 30`, o app já abre no cliente nº 30. Esses argumentos não existem na versão enviada à App Store.

## Enviar para a App Store

1. **Abrir no Xcode:** `open OndeAnotar.xcodeproj`.
2. **Assinatura:** no alvo *OndeAnotar*, aba *Signing & Capabilities*, o Team (`J9L37XX4RB`) já vem preenchido. O bundle ID é `com.diego-serrat.ondeanotar`, no mesmo padrão dos outros apps. Não troque depois do primeiro envio.
3. **App Store Connect:** *Apps → + → Novo app*
   - Plataforma: **macOS**
   - Nome: *Onde Anotar* (precisa estar livre na loja; se não estiver, use algo como "Onde Anotar – Clientes")
   - Idioma principal: **Português (Brasil)**
   - Bundle ID: o mesmo do passo 2
   - SKU: qualquer código, por exemplo `onde-anotar-mac`
4. **Enviar o build:** no Xcode, escolha *Any Mac* como destino → *Product → Archive* → *Distribute App → App Store Connect → Upload*.
5. **Testar antes:** o build aparece no **TestFlight**. Adicione a Marina como testadora para ela instalar no Mac dela antes de publicar.
6. **Ficha da loja:**
   - Categoria: Negócios (já está no app).
   - Privacidade: **"Dados não coletados"**, porque nada sai do Mac.
   - Capturas de tela: rode com `-demo` e capture a janela em 2880×1800 ou 1440×900.
   - Criptografia: já declarada como isenta (`ITSAppUsesNonExemptEncryption = NO`).
7. **Versões seguintes:** aumente *Build* (`CURRENT_PROJECT_VERSION`) a cada envio e *Version* (`MARKETING_VERSION`) a cada lançamento.

> **Quem vai ver o app:** um app publicado na Mac App Store fica disponível para qualquer pessoa. Se ele for só para a Marina, há duas alternativas: ficar no **TestFlight** (cada build vale 90 dias) ou pedir à Apple a **distribuição não listada**, em que o app só é encontrado por quem tem o link.

## Próximos passos (fases 2 e 3 do plano)

- Backup automático diário para uma pasta escolhida (hoje o backup é manual, em Ajustes).
- Lembretes de aniversário com notificações do macOS.
- Planilha do Google aberta dentro do app e, depois, leitura de números pela API do Google.
- Sincronização pelo iCloud entre Macs.
- Exportar o resumo de um encontro em PDF.
- Bloqueio com Touch ID.

## Fonte

Bowlby One SC, de Vernon Adams, sob a SIL Open Font License (`Resources/Fonts/OFL-BowlbyOneSC.txt`). É a fonte do Google Fonts mais próxima do nome na logo.
