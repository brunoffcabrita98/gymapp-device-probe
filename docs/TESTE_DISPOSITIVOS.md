# Guião de teste — GymApp completo

Equipamentos indicados: iPhone 11 Pro com iOS 27.2.1, Apple Watch Series 7 GPS com watchOS 26.6.2, Windows e conta Apple Developer gratuita. A versão anterior foi instalada no iPhone com Sideloadly; o companion Watch não foi detetado nesse teste.

## Instalação única

1. Confirmar que o workflow terminou com sucesso e obter `GymApp-unsigned.ipa` do artefacto da execução pretendida.
2. Comparar `Get-FileHash -Algorithm SHA256 <ficheiro.ipa>` com o ficheiro `.sha256` incluído.
3. Atualizar a instalação existente com a mesma identidade no Sideloadly. Não desinstalar para resolver erros sem uma cópia dos dados.
4. Confirmar a versão e o número de build na aplicação.
5. Consultar a aplicação Watch do iPhone para verificar se o companion incluído ficou disponível. O IPA é único; não existe outro IPA para instalar no relógio.

A ferramenta de assinatura tem de preservar e provisionar os identificadores iPhone e Watch e a capacidade HealthKit no Watch. A inclusão no arquivo não prova que isso aconteceu. Se o companion continuar ausente, registar a etapa e a versão do instalador; os testes iPhone podem prosseguir.

Introduzir credenciais e códigos Apple apenas na ferramenta de instalação. Nunca os colocar em scripts, logs, GitHub ou chat. Assinar pode criar perfis/identificadores e renovar ou revogar certificados; avaliar primeiro as aplicações afetadas antes de aceitar uma revogação.

## Percurso funcional iPhone

Estes são critérios de aceitação a confirmar no equipamento; não constituem uma alegação de execução física prévia.

| Percurso | Verificação |
|---|---|
| Início e navegação | Ecrãs legíveis em iPhone 11 Pro, botões acessíveis e estados vazios claros. |
| Catálogo | Procurar exercício; combinar filtros de músculo e equipamento; consultar instruções e notas. Não devem surgir vídeos sem conteúdo real. |
| Planos | Criar e editar um plano, adicionar e remover exercícios; reabrir e confirmar persistência. |
| Treino | Iniciar um plano, introduzir peso/repetições e concluir séries; confirmar volume apenas das séries concluídas. |
| Recuperação | Fechar e reabrir durante um treino; confirmar os valores já guardados e a possibilidade de continuar. |
| Pausa | Pausar, aguardar e retomar; confirmar que a duração ativa exclui a pausa. |
| Conclusão | Terminar um treino e consultar o resumo e o histórico; não duplicar a sessão ao reabrir. |
| Evolução | Confirmar que recordes e estatísticas derivam dos registos reais; nenhum histórico inventado. |
| Medições e alimentação | Guardar medições e alimentos/calorias manuais; reabrir e confirmar os valores. |
| Cópia local | No Perfil, usar Exportar cópia e guardar o JSON num local privado. Confirmar que contém treino e perfil. Os ficheiros pessoais de fotografia e vídeo não são incluídos. |

A interface 0.4.0 ainda não expõe o restauro do novo formato de cópia. Não enviar exportações com medições ou histórico para o repositório público.

## Watch e Saúde

A instalação e a leitura no relógio continuam por validar com a conta gratuita. Confirmar primeiro que a aplicação existe no Watch e que abre; só depois avaliar comunicação e Saúde.

| Ação | Resultado esperado |
|---|---|
| Abrir ambas as aplicações | Emparelhamento, instalação e contacto imediato apresentados como estados separados. Sessão de comunicação ativa não significa app instalada. |
| Associar ao treino do iPhone | Com um treino ativo, enviar a associação e abrir o companion. Confirmar que os dados recebidos pertencem ao treino e à sessão corretos. Um comando em fila ainda não confirma execução. |
| Iniciar sessão no Watch | Pedido de autorização HealthKit por ação do utilizador, seguido de estado de execução ou erro. |
| Aguardar com o relógio no pulso | Amostra cardíaca real e hora, média, máximo e energia ativa estimada quando disponíveis. Indicação de ausência ou desatualização, sem valores fabricados. |
| Pausar e retomar no Watch | Estado refletido no telefone após receção. |
| Terminar e guardar | Termina e cria um treino real na Saúde. |
| Nova sessão, seguida de descartar | Termina sem criar outro treino na Saúde. |

Para uma sessão apenas de diagnóstico, escolher **Descartar sessão**. Não eliminar outros treinos para limpar a prova. Não terminar forçadamente o processo Watch durante uma sessão: a recuperação HealthKit após esse encerramento não está implementada.

Comparar a hora das amostras e a origem. Não comparar uma média da sessão com uma amostra instantânea. O valor pode ficar visível após o fim; avaliar sempre estado e hora. Dados do Watch demonstram transporte e apresentação das amostras, não uma validação independente do sensor ou do exercício.

## Renovação e evidência

Confirmar re-assinatura com a mesma identidade e preservação dos dados. Repetir após a validade do perfil pessoal antes de considerar a via gratuita adequada ao uso regular.

Registar build, commit, versões do instalador/iOS/watchOS, etapa atingida, resultado e erro expurgado de dados privados. Nunca anexar perfis, certificados, palavras-passe, UDIDs, ficheiros de emparelhamento ou exportações Saúde ao repositório.
