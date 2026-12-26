# GymApp — prova iPhone / Apple Watch

Protótipo nativo para verificar instalação com conta Apple gratuita, comunicação entre dispositivos e leitura de frequência cardíaca. Projeto pessoal, sem servidor, conta na aplicação, serviços pagos ou dependências Swift externas.

Este protótipo foi escrito especificamente para a prova de infraestrutura. Ainda não é o fork funcional do OpenGym e não inclui código ou media desse projeto. A análise anterior do OpenGym permanece no diretório local de trabalho.

## Variantes e ordem de teste

| Variante | Conteúdo | Objetivo |
|---|---|---|
| `iphone` | Uma aplicação iPhone, sem permissões de saúde | Instalar, abrir e confirmar persistência do contador local. |
| `watch` | iPhone e companion Watch, sem HealthKit | Instalar no relógio e trocar mensagens. |
| `health` | iPhone e Watch; HealthKit apenas no relógio | Iniciar uma sessão manualmente, receber batimentos e terminar ou descartar. |

As três variantes usam o mesmo identificador de aplicação iPhone para permitir testar uma atualização. A preservação dos dados depende de manter identificadores e assinatura coerentes; tem de ser comprovada no instalador escolhido.

Configuração própria em [probe.config.json](probe.config.json). Sem Team ID, certificados, credenciais, perfis, App Groups, widgets, compras, NFC ou Associated Domains.

## Verificação local no Windows

Requisito: Node 22 ou posterior. Não é necessário `npm install`.

```powershell
npm run check
node scripts/generate-project.mjs iphone
node scripts/generate-project.mjs watch
node scripts/generate-project.mjs health
```

A geração escreve especificações JSON para XcodeGen e plists em `build/<variante>/`. Não compila aplicações Apple no Windows.

## Compilação no GitHub

O workflow [.github/workflows/ios-probe.yml](.github/workflows/ios-probe.yml) só arranca manualmente. Selecionar **Actions → Build minimo iPhone e Watch → Run workflow**, começando por `iphone`.

Repositório de destino: [brunoffcabrita98/gymapp-device-probe](https://github.com/brunoffcabrita98/gymapp-device-probe), criado como público com autorização do proprietário. O workflow está limitado a repositórios públicos para não iniciar runners macOS sujeitos às quotas/faturação de repositórios privados. Nenhum dado pessoal de saúde ou credencial deve fazer parte dos ficheiros.

Ferramentas fixadas: runner standard `macos-26` ou `macos-26-intel` (alternativa de capacidade), Xcode 26.6, XcodeGen 2.49.1 com checksum SHA-256 e ações GitHub referenciadas por commit. Node usa a linha 24. A imagem macOS pode mudar; o workflow deve falhar se a versão Xcode selecionada deixar de existir.

O workflow executa verificações Node, testes Swift do protocolo, geração do projeto e arquivo Release para dispositivos. Verifica plataforma dos binários, identificadores e relação iPhone/Watch antes de produzir o pacote.

Artefacto: `gymapp-probe-<variante>-<execução>`, retido sete dias, contendo em caso de sucesso:

- `GymProbe-<variante>-unsigned.ipa`;
- checksum `.sha256`;
- `build-metadata.json` com commit, variante, versões e hashes dos executáveis;
- log/resultados de compilação e guião de teste.

Um artefacto pode conter apenas logs quando o build falha. A existência de um ZIP de artefactos não prova sucesso. Um **IPA sem assinatura não fica instalável por ser copiado para o iPhone**. A assinatura e instalação são a etapa seguinte, com intervenção do utilizador.

## Assinatura e instalação

Não há credenciais ou perfis Apple em CI e não se executa assinatura automática. A conta gratuita não disponibiliza TestFlight nem distribuição App Store. Os perfis pessoais expiram após sete dias.

Para o iPhone, avaliar um instalador Windows com suporte a contas gratuitas. Para o Watch, a via gratuita identificada continua experimental: a capacidade de instalar uma aplicação iPhone não demonstra suporte ao companion. A ferramenta exata deve ser confirmada antes de autenticar.

Uma instalação com assinatura pessoal pode criar certificados, perfis e App IDs. Antes de a executar é necessário verificar que não revoga certificados usados por outras aplicações. A autenticação, confirmação de confiança e Developer Mode são efetuados pelo utilizador, fora do chat.

Instruções e critérios: [docs/TESTE_DISPOSITIVOS.md](docs/TESTE_DISPOSITIVOS.md).

## Limites da prova

- O contador, o último estado de treino recebido e as suas amostras ficam no armazenamento local da aplicação. Não se recolhe um histórico contínuo de saúde.
- O treino só começa por ação no Watch. Concluir na variante `health` guarda um treino real na aplicação Saúde; **Descartar sessão** termina sem o guardar.
- A aplicação Saúde pode não disponibilizar amostras lidas mesmo depois de o pedido de autorização terminar com sucesso. A UI mantém a indicação de ausência de amostras.
- Dados antigos mostram a hora da amostra; não são apresentados como medição atual garantida.
- O Watch é o único sensor desta prova; a comparação valida o transporte e a apresentação, não a precisão independente do sensor.
- Não existe recuperação de uma sessão HealthKit após término forçado do processo Watch. Essa recuperação pertence a uma etapa posterior. Não terminar o processo durante um treino em curso; concluir ou descartar primeiro.
- Não há ainda plano de treino, descanso temporizado, catálogo, importação de alimentação ou sincronização social.

## Fontes técnicas

- [Contas Apple e perfis pessoais](https://developer.apple.com/help/account/basics/about-your-developer-account).
- [HealthKit: sessões de treino](https://developer.apple.com/documentation/healthkit/running-workout-sessions).
- [WatchConnectivity](https://developer.apple.com/documentation/watchconnectivity).
- [Processamento de treino em segundo plano](https://developer.apple.com/documentation/bundleresources/information-property-list/wkbackgroundmodes).
- [XcodeGen: especificação](https://github.com/yonaskolb/XcodeGen/blob/2.49.1/Docs/ProjectSpec.md).
- [Runners GitHub](https://docs.github.com/en/actions/reference/runners/github-hosted-runners).
