# Validação local 0.4.0

Executada em Windows, em 28-12-2026. Não equivale a teste no iPhone ou Apple Watch.

- Build Vite mobile, preparação Capacitor e geração do projeto: aprovados.
- Configuração e empacotamento: 8 testes Node aprovados.
- Migração do JSON anterior: 4 testes Node aprovados.
- Regressões e regras novas: 211 testes Vitest aprovados, em 12 ficheiros.
- Navegador Edge, 375 × 812, PT-PT: seis percursos aprovados, sem erros JavaScript.

Percursos do navegador: arranque e navegação; medição e refeição persistidas após reinício; plano com exercício; carga 20 → vazio → 12 e série recuperada após reinício; conclusão com histórico sem PR à primeira sessão; exportação JSON contendo treino, plano, medição e alimentação.

Os pedidos `/exercise-media/` foram bloqueados no contexto do navegador. Estes testes verificam controlos e dados e não avaliam a reprodução visual das demonstrações. As capturas locais desse contexto não contêm os media Gym visual.

Os testes Swift, o arquivo iPhone/Watch e a interface na shell nativa dependem da execução macOS do workflow. Consultar a execução associada ao commit para conhecer o resultado. A assinatura, instalação do companion com a conta gratuita, permissões HealthKit e recolha de sensores exigem o equipamento físico do utilizador e continuam por validar.

Limites conhecidos: instruções portuguesas disponíveis para 1 324 dos 5 632 exercícios; restantes com aviso explícito. Séries avançadas importadas ficam preservadas mas protegidas de edição. A interface exporta o novo formato de cópia sem expor ainda o seu restauro. Não há recuperação HealthKit após encerramento forçado do processo Watch, nem lançamento automático do companion pelo iPhone.

