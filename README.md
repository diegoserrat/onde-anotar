# Onde Anotar

App de Mac para a Marina Aguiar (planejadora financeira) acompanhar clientes, encontros, planilhas, contatos e presentes.

- **SwiftUI + SwiftData**, macOS 14 ou mais novo.
- Os dados ficam **só no Mac**, dentro do contêiner do app. Não há servidor nem coleta de dados.
- O app usa App Sandbox, com acesso apenas aos arquivos que a usuária escolhe (planilhas anexadas, backup, CSV) e à internet só para buscar o endereço pelo CEP (serviço gratuito ViaCEP; só os números do CEP saem do Mac).
- Código em inglês; textos da interface em português.

## O que já funciona

| Tela | O que faz |
|---|---|
| Clientes (inicial) | Tabela com nome e nº do cliente, último contato (data, meio, há quantos dias), aniversário, UF, tipo, telefone/e-mail e encontros. Busca, ordenação por coluna, seta indicando que a linha abre o cliente e um clique para abrir. Botão direito: registrar contato, novo encontro, registrar presente, abrir o WhatsApp, escrever e-mail, editar e arquivar. |
| Filtros na barra lateral | Grupos recolhíveis (fechados por padrão): estados com mais clientes, tipo, e "Atenção" (**Hora de falar**, aniversário em 30 dias, sem encontros, arquivados). |
| Paquerinhas | Quem ainda não fechou, mas está a caminho. Lista própria (sem número de cliente), com um **aviso no topo** de quem está na hora de falar: WhatsApp e "Registrar contato" ali mesmo. "Virou cliente!" dá o próximo nº e leva a pessoa para Clientes. Nova paquerinha: ⇧⌘N. **Toda paquerinha tem um cliente responsável**: sem ele, o cadastro não é salvo. A coluna "Responsável" mostra quem é, e a ficha do cliente lista as paquerinhas dele, com um botão "Nova paquerinha" que já vem com esse cliente escolhido. Um cliente responsável por paquerinhas não pode ser excluído antes de passá-las para outro. As paquerinhas criadas antes da build 4 aparecem num aviso até ganharem um responsável. |
| Lembretes de contato | Cada cliente ou paquerinha pode ter seu prazo ("falar a cada 15 dias"); sem prazo próprio, vale o padrão de Ajustes (clientes e paquerinhas: 1 mês). Passado o prazo desde o último contato, entra em "Hora de falar". No encontro dá para combinar a data de retomar. **O app não manda notificações**: os avisos ficam dentro dele. |
| Arquivo do cliente | "Dados do cliente" recolhido. Planilha **opcional** (link de qualquer lugar ou arquivo anexado, adicionados por botão). Encontros com anotações. Histórico de contatos com o último em destaque. Presentes com data. |
| Cadastro | Máscaras em telefone, e-mail e CEP. O **aniversário é só dia e mês** (dd/mm); um ano gravado antes continua guardado enquanto o dia e o mês não mudarem. O CEP preenche endereço, bairro, cidade e UF sozinho. **De onde veio** completa enquanto se digita, com a lista das origens já usadas, e ao salvar reaproveita a grafia existente ("instagram" vira "Instagram"). |
| Encontro | É salvo como feito com **anotações**; sem elas, vira rascunho. A planilha é opcional. A contagem de encontros é automática. |
| Modais | Todos usam o componente `FormSheet` (título, cliente, Esc cancela, Return confirma). |
| Aniversários | Próximos aniversários, inclusive de cada pessoa dos casais, com atalho para registrar presente. Um **aviso no topo** e um número ao lado de "Aniversários" na barra lateral mostram quem faz aniversário dentro do prazo de aviso (padrão: 1 semana antes; dá para escolher de "no dia" a "1 mês antes" ou desligar). Filtro "Aniversário chegando". |
| Presentes | Todos os presentes enviados, com total gasto. |
| Modo claro e escuro | Botão de lua e sol ao lado do + em todas as telas (⇧⌘L), com animação de meia-volta e mola; com "Reduzir movimento", só esmaece. O app lembra a escolha. |
| Ajustes (⌘,) | Página da janela principal, aberta pela engrenagem no pé da barra lateral (acima do nome do app) ou por ⌘,. **Alertas** (paquerinhas e clientes: falar a cada…; aniversário: avisar quantos dias antes; voltar aos padrões), aparência (igual ao Mac, claro ou escuro), **iCloud** (opcional, com o "i" de vantagens) e backup e restauração em JSON. |
| Ícones das seções | Desenhados para o app (conjunto A do canvas): traço redondo azul com um detalhe coral. Animam ao abrir a seção, ao passar o mouse e, se houver aviso, quando o app abre. Ficam parados com "Reduzir movimento". |

**Número e ID:** o *número do cliente* é a ordem de chegada (26, 30…). Ele é sugerido automaticamente, pode ser editado, nunca se repete e nunca é reaproveitado. Além dele, cada cliente tem um `id` (UUID) interno, gerado no cadastro e que nunca muda. Ele aparece nos dados do cliente.

## Estrutura

```
OndeAnotar/
├─ App/OndeAnotarApp.swift        janela e menu (⌘N novo cliente, ⇧⌘N nova paquerinha, ⌘, Ajustes)
├─ Models/                        Client, Person, Meeting, Contact, Gift (SwiftData)
├─ Services/                      numeração, datas, máscaras, CEP, lembretes, backup, CSV, filtros, dados de exemplo
├─ Views/
│  ├─ Components/                 FormSheet, ClientSheet + ClientActions, MaskedTextField,
│  │                              OptionalLinkField, Card, Tag, FilterChip, DisclosureIndicator
│  ├─ Clients/ Prospects/ Meetings/ Contacts/ Gifts/
│  └─ BirthdaysView, SettingsView, ContentView
└─ Resources/                     cores da marca (claro e escuro), ícone, fonte Bowlby One SC, PrivacyInfo
OndeAnotarTests/                  testes de unidade (Swift Testing)
OndeAnotarUITests/                testes de ponta a ponta (XCUITest): clientes, paquerinhas, aparência
.githooks/                        pre-push que roda a regressão antes de enviar ao GitHub
brand/                            ícone em SVG (opção B, espiral e lápis) e PNG 1024
scripts/                          regression.py (+ tests/), release.sh, render-icon.swift, ExportOptions.plist
.claude/agents/                   agentes: ci-cd, test-engineer, e2e-regression-tester, ui-ux-reviewer, swift-best-practices
.github/workflows/ci.yml          build e testes a cada push
```

**Testes de regressão:** `scripts/regression.py` roda e valida todos os testes de unidade e de ponta a ponta: mostra o resultado por tela, o motivo de cada falha e reprova também se algum teste for pulado ou se houver menos testes que na última vez que passou. `--only Alertas` roda só um grupo (`--list` mostra os grupos); o CI do GitHub usa o mesmo script com `--ci`. Durante a execução o app abre sozinho algumas vezes; não use o mouse nem o teclado. Os testes rodam **só na hora do push** (o commit não roda testes), e nada é enviado ao GitHub enquanto algum teste falhar:

- o hook `.githooks/pre-push` roda a regressão antes de cada push. Depois de clonar o repositório, ative-o com `git config core.hooksPath .githooks`;
- os testes rodam uma vez por versão do código: se o código não mudou desde a última aprovação, o push e o envio ao TestFlight não repetem a regressão;
- `scripts/release.sh` (TestFlight) roda a regressão antes de enviar, a não ser que esse mesmo código já tenha passado;
- toda funcionalidade nova ou correção ganha um teste que a protege.

Os testes de ponta a ponta abrem o app com `-demo -uitest`: dados de exemplo em memória e preferências isoladas, então os dados e as preferências reais nunca são tocados.

**Ícone:** edite `brand/icon.svg` e rode `swift scripts/render-icon.swift`.

**Design:** todas as telas e o ícone estão no canvas "Onde Anotar — identidade visual" (https://claude.ai/artifact/SSeEL1PkbFyXaBELA9VHuq).

**Banco de dados:** os dados ficam no banco `OndeAnotarStore`, dentro do contêiner do app. Nenhuma versão nova pode perder dados:

- a build 1 usava outro banco ("OndeAnotar"). A partir da build 3, o app traz esses dados de volta uma única vez e avisa a Marina. O banco antigo é só lido, nunca alterado;
- antes de uma build nova abrir os dados, o app guarda uma cópia em *Cópias automáticas* (`~/Library/Containers/com.diego-serrat.ondeanotar/Data/Library/Application Support/Cópias automáticas`), mantendo as 10 mais recentes;
- mudar um modelo exige uma versão nova do banco com migração (`OndeAnotar/Models/Schema/SchemaVersions.swift`). Os testes `DataSafetyTests` abrem bancos reais gravados pelas builds 1 e 2 (`OndeAnotarTests/Fixtures`, gerados por `scripts/make-store-fixtures.sh`) e falham se algum dado se perder.

**iCloud (opcional):** em Ajustes → iCloud, "Guardar no iCloud" (desligado por padrão; o "i" explica as vantagens e onde os dados ficam). Vale na próxima vez que o app abrir; antes da primeira vez, o app guarda uma cópia em *Cópias automáticas*. Se o iCloud falhar, o app abre os mesmos dados só no Mac. A build 5 saiu **sem** a permissão do iCloud: o botão aparece desativado, dizendo que o iCloud chega numa próxima versão. As permissões estão prontas em `OndeAnotar-iCloud.entitlements` (contêiner `iCloud.com.diego-serrat.ondeanotar`); depois dos passos abaixo, a configuração Release passa a usar esse arquivo. Debug, testes e CI ficam sempre sem ele. Com o iCloud ligado, mudanças de modelo só podem **acrescentar** campos (com valor padrão ou opcionais), nunca renomear nem remover.

Passos únicos antes da primeira build com iCloud no TestFlight (e então apontar `CODE_SIGN_ENTITLEMENTS` da configuração Release para `OndeAnotar-iCloud.entitlements`):

1. Cadastrar este Mac na conta de desenvolvedor (abrir o projeto no Xcode → alvo OndeAnotar → Signing & Capabilities, que cadastra o Mac; ou em developer.apple.com → Devices, com o *Provisioning UDID* de `system_profiler SPHardwareDataType`). Sem isso, o Xcode não gera o perfil com iCloud e o `scripts/release.sh` falha.
2. Criar o esquema do CloudKit no ambiente Development (rodando uma vez a build Release com o iCloud ligado) e, no CloudKit Console, *Deploy Schema Changes* para Production. Sem o esquema em Production, a build do TestFlight guarda só no Mac.

O projeto usa pastas sincronizadas do Xcode: um arquivo novo dentro de `OndeAnotar/` entra no app sozinho.

## Testar com dados de exemplo

Na versão Debug, abrir o app com o argumento `-demo` usa um banco **em memória** com clientes e paquerinhas inventados e não grava nada. No Xcode, vá em *Product → Scheme → Edit Scheme → Run → Arguments* e adicione `-demo`. Com `-open 30`, o app já abre no cliente nº 30. Esses argumentos não existem na versão enviada à App Store.

## Enviar para a App Store

1. **Abrir no Xcode:** `open OndeAnotar.xcodeproj`.
2. **Assinatura:** no alvo *OndeAnotar*, aba *Signing & Capabilities*, o Team (`J9L37XX4RB`) já vem preenchido. O bundle ID é `com.diego-serrat.ondeanotar`, no mesmo padrão dos outros apps. Não troque depois do primeiro envio.
3. **App Store Connect:** *Apps → + → Novo app*
   - Plataforma: **macOS**
   - Nome: *Onde Anotar* (precisa estar livre na loja; se não estiver, use algo como "Onde Anotar – Clientes")
   - Idioma principal: **Português (Brasil)**
   - Bundle ID: o mesmo do passo 2
   - SKU: qualquer código, por exemplo `onde-anotar-mac`
4. **Enviar o build:** `scripts/release.sh` (roda a regressão, arquiva e envia). Ou no Xcode: *Any Mac* → *Product → Archive* → *Distribute App → App Store Connect → Upload*.
5. **Testar antes:** o build aparece no **TestFlight**. Adicione a Marina como testadora para ela instalar no Mac dela antes de publicar.
6. **Ficha da loja:**
   - Categoria: Negócios (já está no app).
   - Privacidade: **"Dados não coletados"**: os dados ficam no Mac; só o CEP digitado é consultado no ViaCEP, sem identificar ninguém.
   - Capturas de tela: rode com `-demo` e capture a janela em 2880×1800 ou 1440×900.
   - Criptografia: já declarada como isenta (`ITSAppUsesNonExemptEncryption = NO`).
7. **Versões seguintes:** aumente *Build* (`CURRENT_PROJECT_VERSION`) a cada envio e *Version* (`MARKETING_VERSION`) a cada lançamento.

> **Quem vai ver o app:** um app publicado na Mac App Store fica disponível para qualquer pessoa. Se ele for só para a Marina, há duas alternativas: ficar no **TestFlight** (cada build vale 90 dias) ou pedir à Apple a **distribuição não listada**, em que o app só é encontrado por quem tem o link.

## Próximos passos (fases 2 e 3 do plano)

- Backup automático diário para uma pasta escolhida (hoje o backup é manual, em Ajustes).
- Planilha do Google aberta dentro do app e, depois, leitura de números pela API do Google.
- Sincronização pelo iCloud entre Macs.
- Exportar o resumo de um encontro em PDF.
- Bloqueio com Touch ID.

## Fonte

Bowlby One SC, de Vernon Adams, sob a SIL Open Font License (`Resources/Fonts/OFL-BowlbyOneSC.txt`). É a fonte do Google Fonts mais próxima do nome na logo.
