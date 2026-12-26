# Guião de teste — iPhone 11 Pro e Apple Watch Series 7 GPS

Ambiente indicado: iOS 27.2.1, watchOS 26.6.2, Windows e conta Apple Developer gratuita. A execução física depende de assinatura e instalação bem-sucedidas.

## Estado da entrega

Separar os estados: preparado → compilado → assinado → instalado no iPhone → instalado no Watch → dados cardíacos observados → renovação validada. Não inferir um estado a partir do anterior.

## Preparação

1. Obter o artefacto da execução correta do workflow, identificar commit e variante e confirmar que o job terminou com sucesso.
2. No Windows, comparar `Get-FileHash -Algorithm SHA256 <ficheiro.ipa>` com o `.sha256` incluído.
3. Utilizar apenas um instalador cuja origem, versão, suporte à conta gratuita e comportamento com Watch tenham sido revistos.
4. Ligar o iPhone ao Windows por USB e manter o Watch emparelhado com esse iPhone. Os passos de confiança e Developer Mode serão concluídos no equipamento quando forem necessários.
5. Introduzir credenciais e códigos Apple apenas no fluxo de autenticação aprovado. Não os colocar em scripts, logs, GitHub ou chat.

O processo de assinatura pode criar perfis/identificadores e renovar ou revogar certificados; não aceitar revogação de certificados existentes sem avaliar as aplicações afetadas. Não desinstalar aplicações existentes para resolver um erro sem uma cópia dos respetivos dados.

## 1. Variante iphone

| Ação | Resultado esperado |
|---|---|
| Assinar e instalar `GymProbe-iphone-unsigned.ipa` | Aplicação GymApp Prova instalada; nenhuma permissão Saúde solicitada. |
| Abrir | Variante `iphone`, versão e build visíveis. |
| Tocar três vezes em Registar série local | Contador aumenta três unidades. |
| Fechar e reabrir | Contador mantém o valor. |
| Consultar ligação | Emparelhamento, instalação da app Watch e contacto imediato apresentados separadamente. A variante iphone não inclui companion. |

Registar apenas build, etapa e erro expurgado de dados privados. Se a assinatura/instalação falhar, resolver essa etapa antes de avançar.

## 2. Variante watch

Atualizar o mesmo identificador iPhone com `GymProbe-watch-unsigned.ipa`; o instalador tem de assinar e provisionar também o target `.watchkitapp`. Confirmar a instalação no relógio através da aplicação Watch do iPhone; não assumir que o instalador a fez automaticamente.

| Ação | Resultado esperado |
|---|---|
| Abrir ambas as aplicações | Ligação ativa e contacto imediato disponível quando o sistema o permitir. |
| Enviar mensagem no iPhone | Mensagem do iPhone recebida no Watch e confirmação no remetente. |
| Enviar mensagem no Watch | Mensagem do Watch visível no iPhone. |
| Bloquear/reabrir iPhone | Estado da ligação atualizado; entregas em segundo plano podem demorar. |
| Consultar contador iPhone | Valor anterior preservado se a atualização manteve identidade e armazenamento. |

Nenhuma permissão Saúde deve ser pedida nesta variante. Registar uma falha de instalação Watch separadamente de uma falha de comunicação.

## 3. Variante health

Atualizar com `GymProbe-health-unsigned.ipa`. Só o target Watch pede a capacidade HealthKit. O primeiro pedido de acesso deve surgir apenas depois de tocar em **Iniciar sessão** no relógio.

**Impacto:** terminar e guardar cria um treino real na aplicação Saúde. Para uma sessão apenas de diagnóstico, escolher **Descartar sessão**; não apagar depois outros treinos para limpar esta prova.

| Ação | Resultado esperado |
|---|---|
| Iniciar sessão e responder às permissões | Estado de início/execução ou erro explícito; sem batimentos inventados. |
| Aguardar uma leitura com o relógio no pulso | Batimentos e hora da amostra no Watch; os mesmos dados chegam ao iPhone. A cadência depende do sistema/sensor. |
| Registar uma série | Contador do Watch aumenta e é refletido no iPhone. |
| Pausar e retomar | Mudança de estado em ambos os dispositivos. |
| Bloquear o iPhone e registar outra série no relógio | Depois de reabrir e sincronizar, o último total e estado são recuperados, sem incremento duplicado. |
| Terminar e guardar | Sessão termina, um treino é guardado na Saúde e o iPhone recebe o estado final. |
| Nova sessão, seguida de descartar | Sessão termina sem guardar outro treino na Saúde. |

Comparar a hora das amostras e a origem. Não comparar uma média da sessão com uma amostra instantânea. O valor pode ficar visível depois do fim; verificar sempre o estado e a hora. Dados recebidos do Watch não constituem validação independente do exercício ou do sensor.

Não terminar forçadamente o processo Watch durante esta prova; a recuperação de sessões após encerramento do processo não foi implementada. Confirmar que não fica um treino ativo depois de concluir ou descartar.

## 4. Renovação

Confirmar re-assinatura/atualização com a mesma identidade, funcionamento do companion e preservação do contador/último estado. Repetir após o ciclo de sete dias antes de considerar a via gratuita adequada ao uso regular.

## Evidência a registar

Variante, commit, número de build, versões da ferramenta de instalação/iOS/watchOS, etapa atingida, resultado e erro sem dados privados. Nunca anexar perfis, certificados, palavras-passe, UDIDs, ficheiros de emparelhamento ou exportações Saúde ao repositório.
