# GymApp

Aplicação pessoal de ginásio para iPhone, com armazenamento local e aplicação Apple Watch incluída. A versão 0.2.0 evolui a prova de instalação para a primeira versão funcional. Não necessita de servidor, conta na aplicação ou subscrição.

## Um único pacote

A entrega é sempre **GymApp-unsigned.ipa**. Inclui a aplicação iPhone e o companion Watch com o código de treino HealthKit. Não existem IPAs separados para iPhone, Watch ou Saúde.

O identificador iPhone mantém-se `com.brunoffcabrita98.gymapp.probe` para permitir atualizar a instalação anterior. A preservação dos dados depende de o instalador manter a identidade e o armazenamento. A aplicação anterior foi instalada no iPhone com Sideloadly; a instalação no Watch não foi conseguida nessa prova.

Incluir o companion no IPA não garante que o instalador o assine e provisione. A instalação com conta gratuita no Apple Watch continua por validar. A capacidade HealthKit declarada no projeto tem de ser preservada no perfil de assinatura do Watch para funcionar num dispositivo.

## Desenvolvimento e armazenamento

A interface iPhone é SwiftUI; modelos e protocolo de comunicação usam Foundation. O catálogo inicial contém descrições próprias e símbolos do sistema, sem vídeos ou fotografias extraídos de terceiros. As demonstrações do OpenGym ficam pendentes da integração compatível com as respetivas condições de licença; não são apresentadas como vídeos disponíveis nesta entrega.

Os registos de treino, planos, medições e alimentação são locais. Não existe backend social, rankings entre utilizadores, pesquisa de ginásios nem aconselhamento automático de treino ou nutrição nesta versão. Valores de calorias introduzidos pelo utilizador não constituem uma recomendação clínica.

Não desinstalar a aplicação para resolver uma atualização sem exportar previamente os dados. A desinstalação pode eliminar o armazenamento local. Exportações contêm informação pessoal: guardar em local privado e nunca anexar ao repositório público.

## Verificação no Windows

Requisito: Node 22 ou posterior. Não é necessário `npm install`.

```powershell
npm run check
node scripts/generate-project.mjs
```

A geração escreve a especificação XcodeGen e os plists em `build/full/`. Compilar aplicações Apple exige macOS/Xcode; o Windows valida o gerador e os respetivos testes. Os testes Swift são executados no runner macOS.

## Compilação

O workflow [.github/workflows/ios-probe.yml](.github/workflows/ios-probe.yml) arranca em alterações de `main` ou manualmente em **Actions → Build GymApp completo → Run workflow**. O runner predefinido é `macos-26-intel`; `macos-26` continua disponível na execução manual. Não há seleção de variantes.

O repositório [brunoffcabrita98/gymapp-device-probe](https://github.com/brunoffcabrita98/gymapp-device-probe) é público. O workflow exige essa condição antes de iniciar o runner. Não contém segredos Apple, certificados, perfis, dados de saúde nem assinatura automática.

Ferramentas fixadas: Xcode 26.6, XcodeGen 2.49.1 com checksum e ações GitHub referenciadas por commit. Node usa a linha 24. A imagem macOS pode mudar; o workflow falha se o Xcode selecionado deixar de existir.

A pipeline executa os testes Node e Swift, compila o arquivo Release e verifica os dois executáveis de dispositivo, os identificadores, a relação iPhone/Watch, a igualdade das versões e a declaração HealthKit do target Watch. Depois produz um único IPA e executa um percurso de interface no simulador: iniciar treino livre, adicionar exercício, concluir uma série, reabrir o processo, retomar, guardar e consultar o histórico. Esse teste também recolhe capturas dos ecrãs. Uma falha no teste de interface faz falhar o workflow; o IPA já compilado e os logs continuam a ser disponibilizados para diagnóstico.

O artefacto `gymapp-completo-<execução>` é disponibilizado logo após a verificação do arquivo, antes dos testes de interface, e retido durante sete dias. Inclui:

- `GymApp-unsigned.ipa` e checksum SHA-256;
- `build-metadata.json`, com commit, versão, build e hashes dos executáveis;

O artefacto separado `gymapp-evidencia-<execução>` contém logs de compilação, boot e execução, resumo dos testes e capturas PNG quando disponíveis. O IPA não é duplicado nesse artefacto. Os bundles completos de resultados e gravações de vídeo não são publicados.

A existência de um ZIP de artefactos não prova sucesso: uma compilação falhada pode disponibilizar apenas logs. O IPA produzido está **sem assinatura** e requer assinatura e instalação pelo utilizador. A verificação da declaração HealthKit não prova que o instalador final tenha provisionado essa capacidade.

## Teste nos equipamentos

Consultar [docs/TESTE_DISPOSITIVOS.md](docs/TESTE_DISPOSITIVOS.md). Separar sempre compilação, assinatura, instalação iPhone, instalação Watch, comunicação e leitura de amostras cardíacas.

Na aplicação Watch, o treino de Saúde começa por ação no relógio. **Terminar e guardar** cria um treino real na aplicação Saúde; **Descartar sessão** termina sem o guardar. Não existem batimentos ou calorias simulados. A última amostra recebida pode estar desatualizada e deve ser avaliada com a respetiva hora.

A recuperação de uma sessão HealthKit depois do encerramento forçado do processo Watch ainda não foi implementada. Concluir ou descartar a sessão antes de encerrar a aplicação do relógio. Os contadores de séries do teste Watch e os registos detalhados de séries do iPhone são estruturas diferentes; não assumir sincronização bidirecional dos planos ou do histórico.
