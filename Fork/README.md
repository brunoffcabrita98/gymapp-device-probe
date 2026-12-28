# GymApp: fork pessoal e não comercial do openGym

Base integral: [DuarteSantos8/openGym](https://github.com/DuarteSantos8/openGym), revisão `1160bc003c7f568482331a089dcba18e6a472036` (1.4.7). A aplicação usa o frontend React/Vite original completo e uma shell Capacitor iOS local. Não é uma extração das animações para o protótipo SwiftUI independente.

O código e as alterações deste fork seguem a GNU AGPL v3, incluída em `LICENSE`. Os avisos upstream estão integralmente em `NOTICE.md`. Os media têm condições próprias: este fork não comercial mantém apenas os ficheiros originais de 180 px, inalterados e dentro da aplicação derivada. Não disponibiliza uma API ou pacote independente de media, nem versões de maior resolução. A exceção App Store do autor não abrange este fork; a entrega atual é uma IPA pessoal sem assinatura para instalação pelo utilizador.

Os media não são usados como entrada de ferramentas de IA. Os testes automáticos inspecionam ficheiros, URLs e controlos; não se devem abrir com ferramentas de IA capturas ou vídeos que contenham os media Gym visual.

## Construção

O workflow obtém o checkout completo da revisão identificada em `build/opengym-fork`, aplica `Fork/patches/*.patch` e copia os módulos de `Fork/Web` e `Fork/UI` antes de instalar as dependências. `Fork/scripts/build-fork.mjs` usa `VITE_MOBILE=1`, sem backend e sem histórico fictício, executa o empacotamento upstream e o CLI Capacitor. O XcodeGen prepara a shell e o CocoaPods liga os plugins iOS.

A entrada ativa é `GymAppShell.jsx`: quatro separadores em PT-PT com um único tema. Reutiliza o armazenamento Zustand, cálculo de sessões, recordes, progressão e componentes de media originais. Os componentes antigos continuam no código do fork, mas não constituem uma segunda interface de navegação. A cobertura de tradução está documentada em [UI/locale/README.md](UI/locale/README.md).

Conservar a identidade `com.brunoffcabrita98.gymapp.probe` e atualizar a instalação existente. O IPA inclui o companion Watch; o seu funcionamento continua adiado até existir uma instalação e assinatura válidas no relógio.

## Dados anteriores

A ponte `GymAppBridge` lê `ApplicationSupport/GymApp/gym-data-v1.json` e preserva esse ficheiro. Só um armazenamento OpenGym local vazio permite a importação inicial. Um ficheiro OpenGym existente ou ilegível nunca é substituído silenciosamente.

A conversão mantém planos, sessões, séries, datas, pausas, cargas, repetições e notas. Os exercícios com correspondência explícita usam o ID original OpenGym; os restantes conservam-se como exercícios personalizados, com referência ao ID legado e sem animação de outro movimento. Uma reabertura não deve duplicar o histórico.

Medições, alimentação e objetivos mantêm-se no ficheiro GymApp original e são acessíveis diretamente no separador **Perfil**, sem abrir outro ecrã nativo. A ponte lê e grava apenas estes campos; preserva o histórico e os planos legados. A cópia JSON reúne o estado de treino e o perfil, excluindo os ficheiros locais de fotografias e vídeos. O restauro deste novo formato ainda não está exposto na interface. Não existe sincronização bidirecional automática destes dados com as medições próprias do OpenGym, que permanecem preservadas.

O ficheiro legado preservado e a manutenção do bundle ID não substituem a validação da atualização pelo instalador no equipamento. Exportar uma cópia antes de reinstalar ou mudar a identidade de assinatura.

## Verificação

- Testes Foundation/Swift: edição numérica, recordes, dados e persistência reais em diretórios temporários.
- Testes Node da conversão GymApp e do empacotamento.
- Testes Vitest das regras OpenGym alteradas: primeira execução estabelece referência; apenas melhorias posteriores geram PR.
- Arquivo para dispositivos: IDs, versões, plataformas e famílias iPhone/Watch.
- Testes de interface: navegação PT-PT e formulários unificados com persistência através da ponte nativa. Indicar sempre separadamente o que foi efetivamente executado no navegador, simulador e dispositivo.

As dependências de execução foram atualizadas dentro dos intervalos de versões compatíveis via `npm audit fix`. Os resultados da auditoria devem ser revalidados no momento da compilação; não são aplicadas atualizações principais forçadas.

## Correção de configuração do pacote já compilado

O build 15 compilou os dois executáveis, mas encerrou no arranque: o plugin nativo opcional SplashScreen exigia um storyboard ausente. As compilações novas incluem o storyboard. Se os runners macOS estiverem indisponíveis, `scripts/repackage-config.py` permite desativar apenas esse plugin no nosso IPA original sem assinatura. O frontend já trata a ausência do plugin em `handOverFromLaunchScreen`; o ecrã inicial HTML permanece disponível.

O script aceita exclusivamente o SHA-256 conhecido do build 15. Confirma que o código Swift e o frontend não mudaram desde a compilação, mantém os dois executáveis e todos os media byte a byte, preserva permissões ZIP, atualiza os números de build nos dois Info.plist e regista separadamente a compilação original e o empacotamento. Nunca assina aplicações nem aceita uma aplicação assinada. Esta entrega exige assinatura posterior pelo Sideloadly e não equivale a uma nova execução dos testes UI. **Não serve para construir a versão 0.4.0**, que altera Swift e frontend e exige uma compilação nativa nova.

Executar com Python 3.11 ou superior, a partir de um checkout limpo do commit de empacotamento:

```powershell
python Fork/scripts/repackage-config.py build/artifacts/full-15/ipa/GymApp-unsigned.ipa build/artifacts/full-20/ipa/GymApp.ipa --build 20 --source-commit (git rev-parse HEAD)
python -m unittest discover -s Fork/tests -p "test_*.py"
```
