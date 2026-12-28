# GymApp — fork pessoal do openGym

A versão 0.4.0 usa o motor e o catálogo openGym com uma interface GymApp única, em português de Portugal: **Treinar, Exercícios, Evolução e Perfil**. Planos, sessões, histórico, medições, alimentação e objetivos partilham o mesmo aspeto. A base está fixada em `DuarteSantos8/openGym@1160bc003c7f568482331a089dcba18e6a472036`.

A entrega continua a ser **um único `GymApp-unsigned.ipa`**, com iPhone e companion Watch. A instalação e os sensores no relógio continuam por validar; a utilização no iPhone não depende deles.

## Licenças e recursos

Código AGPL v3: ver `LICENSE`. Os avisos originais estão integralmente em `NOTICE.md`. Os media têm licença própria: este fork não comercial mantém os ficheiros de 180 px inalterados dentro da aplicação derivada. Não é uma biblioteca, API ou pacote independente de imagens. A exceção App Store do autor não abrange este fork. Não usar os media como entrada de ferramentas de IA.

Detalhes de proveniência, construção e dados: [Fork/README.md](Fork/README.md).

## Trabalhar de forma independente

Não é necessário esta conversa nem um servidor nosso para usar a aplicação ou continuar o projeto. O código e os scripts estão neste repositório. O desenvolvimento pode ser feito no Windows; o GitHub Actions faz a compilação macOS/Xcode. Para executar a compilação Apple numa máquina própria seria necessário macOS/Xcode.

1. Instalar Node 24 e Git no Windows e clonar este repositório.
2. Obter a base fixada em `build/opengym-fork` com Git e fazer checkout da revisão indicada acima. Esta pasta é uma cache de construção e está ignorada no repositório principal.
3. Executar `node Fork/scripts/build-fork.mjs --prepare-only`, depois `npm ci` dentro de `build/opengym-fork/frontend`.
4. As alterações mantidas são `Fork/patches/`, módulos em `Fork/Web/`, a interface em `Fork/UI/` e fontes iOS em `Fork/NativeShell/` e `Native/`. As alterações feitas apenas na cache `build/` não são publicadas por um push do repositório principal; devem ser preservadas num patch antes de reconstruir.
5. Executar `node Fork/scripts/build-fork.mjs` e `npm run check` na raiz. Testes de migração: `node --test Fork/tests/gymapp-migration.test.mjs`.
6. Enviar as alterações para `main`. O workflow compila e disponibiliza o IPA em Actions. Usar Sideloadly com a mesma identidade para atualizar o iPhone.

O Windows prepara e testa o frontend/configuração. Os testes Swift e a compilação iOS são executados no Mac do GitHub. Não colocar Apple IDs, palavras-passe, certificados, perfis, fotografias pessoais ou dados reais de saúde neste repositório.

## Dados e atualização

O identificador iPhone mantém-se `com.brunoffcabrita98.gymapp.probe`. Atualizar sem desinstalar; a preservação do contentor também depende do instalador manter a identidade. Fazer uma exportação antes de reinstalações ou mudanças de conta/identificador.

A migração inicial lê e preserva o JSON da versão 0.2.0. Só importa planos e treinos quando o armazenamento OpenGym está vazio. Mantém datas, séries, cargas, repetições, pausas e notas. Correspondências de exercícios são explícitas; os restantes são preservados como personalizados. Não há migração destrutiva nem substituição silenciosa de um armazenamento OpenGym existente.

Medições, alimentos e objetivos continuam no armazenamento GymApp original, acessível diretamente em **Perfil**, através da ponte nativa. Os treinos usam o armazenamento local do motor OpenGym. **Exportar cópia** reúne ambos num JSON; não inclui os ficheiros pessoais de fotografia ou vídeo. A interface atual permite exportar, mas ainda não disponibiliza um restauro deste novo formato. Não existe sincronização bidirecional com o campo de peso antigo do OpenGym, que permanece preservado nos dados de treino.

O catálogo contém 5 632 exercícios com nomes portugueses. Existem instruções portuguesas para 1 324; os restantes apresentam a demonstração original e um aviso sobre a revisão das instruções. Séries avançadas importadas (por exemplo drop sets) ficam preservadas e protegidas de edição nesta interface.

## Apple Watch

O companion lê frequência cardíaca, média, máximo e energia ativa estimada pelo HealthKit e envia os dados pelo WatchConnectivity. A associação exige os identificadores do treino e da sessão. Ausência de amostras e medições antigas são indicadas explicitamente. A receção de um comando não confirma a sua execução.

Não existe instalação automática garantida com a conta gratuita e o Sideloadly. É necessário o companion estar instalado e autorizado no relógio. Abrir a aplicação no Watch manualmente; o iPhone não o lança através do HealthKit. Não está implementada a recuperação de uma sessão HealthKit após o processo do relógio ser terminado. Compilar o IPA, instalar o companion e confirmar sensores no equipamento são validações distintas. Não é necessário contratar serviços para construir este código.

## Build e evidência

O workflow público `.github/workflows/ios-probe.yml` usa Node 24, Xcode 26.3 no macOS 15 ou Xcode 26.6 no macOS 26, XcodeGen 2.49.1 com checksum e CocoaPods. Usa apenas os runners standard indicados nas opções e não usa credenciais Apple. Exige repositório público antes de iniciar o runner, evitando execução de macOS num repositório privado sujeito a quotas/faturação.

O artefacto `gymapp-completo-N` contém apenas um IPA, SHA-256 e metadados. `gymapp-evidencia-N` contém logs/resultados separados, sem duplicar o IPA. A retenção é de sete dias. O IPA está sem assinatura e precisa de ser assinado pelo instalador.

Um ZIP disponível não prova que todos os testes passaram: consultar o resultado de cada etapa. Separar sempre compilação, verificações de pacote, testes em simulador, assinatura e teste físico no iPhone/Watch.
