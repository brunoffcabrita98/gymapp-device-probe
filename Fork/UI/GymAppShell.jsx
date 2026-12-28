import { useEffect, useMemo, useRef, useState } from 'react'
import { useStore } from '../store/useStore.js'
import Media, { Thumb } from '../components/Media.jsx'
import { CATALOGUE, EXIDX } from './exercises.ts'
import { sessionVolume, defaultConfig } from './history.ts'
import { pauseWorkout, resumeWorkout, elapsedMs } from './workout-pause.js'
import { hideBoot } from './boot.js'
import { readProfile, saveProfile, readWatchState, sendWatchCommand } from './gymapp-platform.js'
import { nameFor, instructionsFor, muscleLabel, equipmentLabel, localiseCatalogue } from './gymapp-locale.js'
import { clone, buildBackup, id, day, number, duration, dateOf, unitOf, completedCount, decimal, fieldsFor, draftValues, parseRow, protectedRow, protectedSession, createSession, sessionExercise, completeSession, weekStats, previousSets, maxRecords, watchFor, workoutDuration } from './gymapp-domain.js'
import './gymapp.css'

const catalogue = CATALOGUE
const emptyWatch = { available: false, activated: null, paired: null, installed: null, reachable: null }
const isRunningWatch = watch => ['starting', 'running', 'paused'].includes(watch?.current?.state)
const lookup = exerciseId => EXIDX[exerciseId] || { id: exerciseId, n: 'Exercício guardado', tg: '', eq: '' }
const Metric = ({ value, label, testId }) => <div className="ga-metric"><strong data-testid={testId}>{value}</strong><span>{label}</span></div>
const Card = ({ children, className = '' }) => <section className={`ga-card ${className}`}>{children}</section>
const Empty = ({ children }) => <Card className="ga-empty"><span aria-hidden="true">◇</span><p>{children}</p></Card>
const Button = ({ children, primary, danger, className = '', ...props }) => <button {...props} className={`ga-button ${primary ? 'ga-primary' : ''} ${danger ? 'ga-danger' : ''} ${className}`}>{children}</button>
const Field = ({ label, ...props }) => <label className="ga-field"><span>{label}</span><input {...props} /></label>
const TextArea = ({ label, ...props }) => <label className="ga-field"><span>{label}</span><textarea rows={3} {...props} /></label>

export default function GymAppShell() {
  const { S, ready } = useStore()
  const [tab, setTab] = useState('train')
  const [stack, setStack] = useState([])
  const [message, setMessage] = useState('')
  const [failure, setFailure] = useState('')
  const [confirmation, setConfirmation] = useState(null)
  const [watch, setWatch] = useState(emptyWatch)
  const [bootError, setBootError] = useState('')
  const [, translated] = useState(0)
  const booted = useRef(false)
  const lastWatch = useRef('')
  const update = producer => { try { useStore.getState().update(producer) } catch (error) { setFailure(error.message || 'Não foi possível guardar a alteração.'); throw error } }
  const open = page => setStack(previous => [...previous, { ...page, key: id() }])
  const back = () => setStack(previous => previous.slice(0, -1))
  const ask = (text, action) => setConfirmation({ text, action })
  const execute = async action => { try { await action() } catch (error) { setFailure(error.message || 'Não foi possível concluir a operação.') } }

  useEffect(() => {
    localiseCatalogue().then(() => translated(x => x + 1)).catch(() => setMessage('Algumas traduções do catálogo não puderam ser carregadas.'))
    if (!booted.current) { booted.current = true; useStore.getState().boot().catch(error => { hideBoot(); setBootError(error.message || 'Não foi possível abrir os dados locais.') }) }
  }, [])
  useEffect(() => { if (ready) hideBoot() }, [ready])
  useEffect(() => { if (!message) return; const timer = setTimeout(() => setMessage(''), 6500); return () => clearTimeout(timer) }, [message])
  useEffect(() => {
    let active = true
    const poll = async () => {
      try {
        const state = await readWatchState()
        if (!active) return
        setWatch(state || emptyWatch)
        const key = JSON.stringify(state?.current || null)
        if (!state?.current || key === lastWatch.current) return
        lastWatch.current = key
        const currentS = useStore.getState().S
        const running = watchFor(currentS.active, state)
        const history = (currentS.workouts || []).find(w => watchFor(w, state))
        if (running || history) update(draft => {
          if (running && draft.active?.id === running.workoutID && draft.active.gymappWatchSessionId === running.sessionID) draft.active.gymappBiometrics = running
          if (history) { const target = draft.workouts.find(w => w.id === history.id); if (target && target.gymappWatchSessionId === state.current.sessionID) target.gymappBiometrics = watchFor(target, state) }
        })
      } catch { if (active) setWatch({ ...emptyWatch, notice: 'Não foi possível consultar o estado do relógio.' }) }
    }
    poll(); const timer = setInterval(poll, 3000)
    return () => { active = false; clearInterval(timer) }
  }, [])
  const command = async (action, workout, sessionID = workout?.gymappWatchSessionId) => {
    if (!workout?.id || !sessionID) return
    try { const result = await sendWatchCommand({ action, workoutID: workout.id, sessionID }); if (result?.message) setMessage(result.message) }
    catch (error) { setMessage(error.message || 'O relógio não confirmou o comando. O treino no iPhone continua disponível.') }
  }
  const start = routine => execute(async () => {
    if (useStore.getState().S.active) { open({ type: 'workout' }); return }
    const session = createSession(useStore.getState().S, routine)
    update(draft => { draft.active = session })
    open({ type: 'workout' })
    if (watch.available && watch.installed && !isRunningWatch(watch)) await command('start', session)
  })
  const pause = () => execute(async () => { const before = useStore.getState().S.active; if (!before) return; const wasPaused = !!before.pausedAt; update(draft => { if (wasPaused) resumeWorkout(draft.active); else pauseWorkout(draft.active) }); await command(wasPaused ? 'resume' : 'pause', before) })
  const finish = () => ask('Terminar e guardar este treino? As séries não concluídas ficam identificadas como tal.', async () => {
    const before = useStore.getState().S.active
    const completed = completeSession(useStore.getState().S)
    update(draft => { draft.workouts = [...(draft.workouts || []), completed]; draft.active = null })
    setStack([{ type: 'summary', workoutId: completed.id, key: id() }])
    await command('finish', before)
  })
  const discard = () => ask('Descartar este treino em curso e as séries que registaste nele?', async () => { const previous = useStore.getState().S.active; update(draft => { draft.active = null }); setStack([]); await command('discard', previous) })
  const shared = { S, update, open, back, ask, execute, watch, command, start }
  const renderPage = page => {
    if (page.type === 'catalogue') return <Catalogue {...shared} choose={page.choose} selected={page.selected || []} />
    if (page.type === 'exercise') return <ExerciseDetail {...shared} exerciseId={page.exerciseId} />
    if (page.type === 'plan') return <PlanEditor {...shared} routineId={page.routineId} />
    if (page.type === 'workout') return <Workout {...shared} pause={pause} finish={finish} discard={discard} />
    if (page.type === 'summary') return <SessionDetail {...shared} workoutId={page.workoutId} />
    return null
  }
  if (bootError) return <div className="gymapp"><main className="ga-main"><h1>Não foi possível abrir a aplicação</h1><p role="alert">{bootError}</p><p>Os dados existentes foram preservados. Fecha e volta a abrir a aplicação.</p></main></div>
  if (!ready) return <div className="gymapp"><main className="ga-main"><h1>GymApp</h1><p role="status">A abrir os teus treinos…</p></main></div>
  return <div className="gymapp" data-testid="gymapp-shell">
    <div hidden={stack.length > 0}>
      <header className="ga-brand">GymApp <span aria-hidden="true">ϟ</span></header>
      <main className="ga-main">
        {tab === 'train' && <TrainingHome {...shared} />}
        {tab === 'catalogue' && <Catalogue {...shared} />}
        {tab === 'progress' && <Progress {...shared} />}
        {tab === 'profile' && <Profile {...shared} />}
      </main>
      <nav className="ga-tabs" aria-label="Navegação principal">{[['train', 'Treinar', '◈'], ['catalogue', 'Exercícios', '▦'], ['progress', 'Evolução', '↗'], ['profile', 'Perfil', '◎']].map(([value, label, icon]) => <button key={value} onClick={() => setTab(value)} aria-current={tab === value ? 'page' : undefined} data-testid={`tab-${value}`}><span aria-hidden="true">{icon}</span>{label}</button>)}</nav>
    </div>
    {stack.map((page, index) => <section key={page.key} className="ga-overlay" hidden={index !== stack.length - 1} aria-modal={index === stack.length - 1 ? 'true' : undefined} role="dialog"><header className="ga-overlay-header"><button onClick={back} aria-label="Voltar">‹ Voltar</button><span>GymApp</span></header><div className="ga-overlay-body">{renderPage(page)}</div></section>)}
    {(failure || message) && <div className={`ga-notice ${failure ? 'ga-error' : ''}`} role={failure ? 'alert' : 'status'}>{failure || message}<button onClick={() => { setFailure(''); setMessage('') }} aria-label="Fechar aviso">×</button></div>}
    {confirmation && <div className="ga-confirm-backdrop"><section className="ga-confirm" role="alertdialog" aria-modal="true"><h2>Confirmar</h2><p>{confirmation.text}</p><Button primary onClick={() => { const action = confirmation.action; setConfirmation(null); execute(action) }}>Confirmar</Button><Button onClick={() => setConfirmation(null)}>Cancelar</Button></section></div>}
  </div>
}

function TrainingHome({ S, open, start }) {
  const stats = weekStats(S)
  return <>
    <p className="ga-eyebrow">{new Date().toLocaleDateString('pt-PT', { weekday: 'long', day: 'numeric', month: 'long' })}</p>
    <h1>O teu próximo<br />melhor treino.</h1>
    <Card><p className="ga-eyebrow ga-lime">ESTA SEMANA</p><div className="ga-metrics"><Metric value={stats.count} label="treinos" /><Metric value={number(stats.volume)} label={`${unitOf(S)} de volume`} /><Metric value={stats.sets} label="séries" /></div></Card>
    <Button primary onClick={() => start()} data-testid={S.active ? 'resume-workout' : 'start-free-workout'}>{S.active ? `Retomar · ${S.active.name || 'Treino em curso'}` : '▶ Começar treino livre'}</Button>
    <div className="ga-section-title"><h2>Os teus planos</h2><button aria-label="Criar plano" onClick={() => open({ type: 'plan' })} data-testid="create-plan">＋</button></div>
    {!(S.routines || []).length && <Empty>Cria o teu primeiro plano ou começa um treino livre.</Empty>}
    {(S.routines || []).map(routine => <Card key={routine.id}><button className="ga-card-link" onClick={() => open({ type: 'plan', routineId: routine.id })}><span className="ga-lime ga-plan-symbol" aria-hidden="true">◈</span><strong>{routine.name}</strong><small>{(routine.ex || []).length} exercícios{routine.note ? ` · ${routine.note}` : ''}</small><span className="ga-card-arrow" aria-hidden="true">↗</span></button><Button onClick={() => start(routine)}>Iniciar treino</Button></Card>)}
    <p className="ga-muted ga-small">Os teus planos e treinos ficam neste telefone. Não é necessária uma conta nem uma subscrição.</p>
  </>
}

function ExerciseRow({ exercise, open, choose, selected }) {
  return <article className="ga-exercise-row"><button className="ga-exercise-open" onClick={() => open({ type: 'exercise', exerciseId: exercise.id })}><span className="ga-thumb"><Thumb ex={exercise} /></span><span><strong>{nameFor(exercise)}</strong><small>{muscleLabel(exercise.tg || exercise.bp)} · {equipmentLabel(exercise.eq)}</small></span></button>{choose && <button className="ga-add-exercise" aria-label={`${selected ? 'Adicionado' : 'Adicionar'} ${nameFor(exercise)}`} disabled={selected} onClick={() => choose(exercise.id)}>{selected ? '✓' : '＋'}</button>}</article>
}
function Catalogue({ S, open, choose, selected = [] }) {
  const [query, setQuery] = useState('')
  const [muscle, setMuscle] = useState('')
  const [equipment, setEquipment] = useState('')
  const [limit, setLimit] = useState(40)
  const [added, setAdded] = useState([])
  const normalise = text => String(text || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
  const available = useMemo(() => [...catalogue, ...(S.customEx || []).filter(ex => !catalogue.some(item => item.id === ex.id))], [S.customEx])
  const filtered = useMemo(() => available.filter(ex => (!muscle || ex.tg === muscle) && (!equipment || ex.eq === equipment) && normalise(`${nameFor(ex)} ${ex.n} ${muscleLabel(ex.tg)} ${equipmentLabel(ex.eq)}`).includes(normalise(query))), [query, muscle, equipment, available])
  const muscles = useMemo(() => [...new Set(available.map(e => e.tg).filter(Boolean))].sort((a, b) => muscleLabel(a).localeCompare(muscleLabel(b), 'pt-PT')), [available])
  const equipmentTypes = useMemo(() => [...new Set(available.map(e => e.eq).filter(Boolean))].sort((a, b) => equipmentLabel(a).localeCompare(equipmentLabel(b), 'pt-PT')), [available])
  return <><h1>{choose ? 'Adicionar exercícios' : 'Exercícios'}</h1><Field label="Pesquisar exercícios" type="search" placeholder="Nome, músculo ou equipamento" value={query} onChange={event => { setQuery(event.target.value); setLimit(40) }} data-testid="catalogue-search" />
    <div className="ga-filters"><label>Músculo<select value={muscle} onChange={event => { setMuscle(event.target.value); setLimit(40) }}><option value="">Todos</option>{muscles.map(value => <option key={value} value={value}>{muscleLabel(value)}</option>)}</select></label><label>Equipamento<select value={equipment} onChange={event => { setEquipment(event.target.value); setLimit(40) }}><option value="">Todos</option>{equipmentTypes.map(value => <option key={value} value={value}>{equipmentLabel(value)}</option>)}</select></label></div>
    <p className="ga-muted" data-testid="catalogue-count">{filtered.length} exercícios</p><div className="ga-exercise-list">{filtered.slice(0, limit).map(ex => <ExerciseRow key={ex.id} exercise={ex} open={open} choose={choose ? exerciseId => { choose(exerciseId); setAdded(previous => [...previous, exerciseId]) } : null} selected={[...selected, ...added].includes(ex.id)} />)}</div>
    {filtered.length === 0 && <Empty>Sem resultados. Experimenta outro nome ou remove um filtro.</Empty>}
    {filtered.length > limit && <Button onClick={() => setLimit(n => n + 40)}>Mostrar mais exercícios</Button>}
  </>
}

function ExerciseDetail({ exerciseId, S, update }) {
  const exercise = lookup(exerciseId)
  const records = maxRecords(S, exerciseId)
  const history = previousSets(S, exerciseId)
  const [note, setNote] = useState(S.exNotes?.[exerciseId] || '')
  const instructions = instructionsFor(exercise)
  return <><h1>{nameFor(exercise)}</h1><p className="ga-muted">{muscleLabel(exercise.tg || exercise.bp)} · {equipmentLabel(exercise.eq)}</p><Card className="ga-demonstration"><Media ex={exercise} id={`gymapp-${exerciseId}`} sayAs={nameFor(exercise)} /><p className="ga-small ga-muted">Demonstração de execução · toca na imagem para pausar ou reproduzir.</p></Card>
    <h2>Os teus melhores resultados</h2><Card><div className="ga-metrics"><Metric value={number(records.weight)} label={`maior carga · ${unitOf(S)}`} /><Metric value={records.reps} label="repetições" /></div><div className="ga-metrics"><Metric value={number(records.oneRM)} label={`1RM estimado · ${unitOf(S)}`} /><Metric value={number(records.volume)} label={`melhor série · ${unitOf(S)}`} /></div><p className="ga-small ga-muted">A primeira sessão estabelece a referência. O 1RM é uma estimativa de Epley para séries até 12 repetições.</p></Card>
    <h2>Como executar</h2>{instructions?.length ? <ol className="ga-instructions">{(Array.isArray(instructions) ? instructions : [instructions]).map((instruction, index) => <li key={index}>{String(instruction).replace(/<[^>]*>/g, '')}</li>)}</ol> : <p className="ga-muted">Consulta a demonstração de execução deste exercício.</p>}
    <TextArea label="As tuas notas" placeholder="Ajuste do banco, pega, técnica…" value={note} maxLength={4000} onChange={event => setNote(event.target.value)} /><Button onClick={() => update(draft => { draft.exNotes = { ...(draft.exNotes || {}), [exerciseId]: note } })}>Guardar notas</Button>
    <h2>Histórico deste exercício</h2>{!history.length && <Empty>Ainda não existem séries concluídas para comparar.</Empty>}{history.slice(0, 20).map(({ workout, entry }, index) => <Card key={`${workout.id}-${index}`}><strong>{workout.name || 'Treino'}</strong><p className="ga-muted ga-small">{dateOf(workout)}</p><SetSummary entry={entry} unit={unitOf(S)} /></Card>)}
    <p className="ga-small ga-muted">Demonstrações: © Aliaksandr Makatserchyk, Gym visual. Conteúdo original do fork não comercial openGym, mantido inalterado a 180 px. Créditos e condições na aplicação.</p>
  </>
}

function PlanEditor({ routineId, S, update, open, back, ask, start }) {
  const existing = (S.routines || []).find(r => r.id === routineId)
  const [plan, setPlan] = useState(() => clone(existing || { id: id(), name: '', note: '', ex: [] }))
  const [error, setError] = useState('')
  const edit = (index, key, value) => setPlan(previous => ({ ...previous, ex: previous.ex.map((slot, i) => i === index ? { ...slot, [key]: value } : slot) }))
  const save = () => {
    if (!plan.name.trim() || !plan.ex.length) { setError('Indica um nome e adiciona pelo menos um exercício.'); return }
    const saved = { ...plan, name: plan.name.trim() }
    update(draft => { const index = draft.routines.findIndex(r => r.id === saved.id); if (index >= 0) draft.routines[index] = saved; else draft.routines.push(saved) }); back()
  }
  return <><h1>{existing ? 'Editar plano' : 'Novo plano'}</h1><Field label="Nome do plano" value={plan.name} maxLength={200} onChange={event => setPlan(previous => ({ ...previous, name: event.target.value }))} data-testid="plan-name" /><TextArea label="Notas do plano" value={plan.note || ''} onChange={event => setPlan(previous => ({ ...previous, note: event.target.value }))} />
    {plan.ex.map((slot, index) => <Card key={`${slot.id}-${index}`}><strong>{nameFor(lookup(slot.id))}</strong><p className="ga-muted ga-small">{slot.mode === 'time' ? 'Por tempo' : slot.mode === 'cardio' ? 'Cardio' : slot.mode === 'distance' ? 'Por distância' : 'Carga e repetições'} · {slot.sets || 3} séries</p><div className="ga-row-actions"><Button disabled={index === 0} onClick={() => setPlan(previous => { const copy = [...previous.ex]; [copy[index - 1], copy[index]] = [copy[index], copy[index - 1]]; return { ...previous, ex: copy } })}>↑ Subir</Button><Button danger onClick={() => setPlan(previous => ({ ...previous, ex: previous.ex.filter((_, i) => i !== index) }))}>Remover</Button></div>{['reps', undefined].includes(slot.mode) && <div className="ga-input-grid"><label>Séries<select value={slot.sets || 3} onChange={event => edit(index, 'sets', Number(event.target.value))}>{[1, 2, 3, 4, 5, 6, 8, 10].map(n => <option key={n}>{n}</option>)}</select></label><label>Repetições<select value={slot.reps || 10} onChange={event => edit(index, 'reps', Number(event.target.value))}>{Array.from({ length: 30 }, (_, i) => i + 1).map(n => <option key={n}>{n}</option>)}</select></label></div>}</Card>)}
    <Button onClick={() => open({ type: 'catalogue', selected: plan.ex.map(e => e.id), choose: exerciseId => setPlan(previous => previous.ex.some(e => e.id === exerciseId) ? previous : ({ ...previous, ex: [...previous.ex, { id: exerciseId, ...defaultConfig(exerciseId) }] })) })}>＋ Adicionar exercício</Button>
    {error && <p className="ga-error-text" role="alert">{error}</p>}<Button primary onClick={save} data-testid="plan-save">Guardar plano</Button>
    {existing && <><Button onClick={() => start(existing)}>Iniciar plano guardado</Button><Button danger onClick={() => ask('Eliminar este plano? Os treinos já concluídos ficam no histórico.', () => { update(draft => { draft.routines = draft.routines.filter(r => r.id !== existing.id) }); back() })}>Eliminar plano</Button></>}
  </>
}

function SetEditor({ entry, row, index, change, toggle, remove, disabled, unit }) {
  const [draft, setDraft] = useState(() => draftValues(entry, row))
  const focused = useRef(false)
  useEffect(() => { if (!focused.current) setDraft(draftValues(entry, row)) }, [row.w, row.r, row.min, row.speed, row.km, row.m, row.sec])
  if (protectedRow(row)) return <div className="ga-protected"><strong>Série avançada preservada</strong><pre>{JSON.stringify(row, null, 2)}</pre></div>
  const fields = fieldsFor(entry, row)
  const parsed = parseRow(entry, row, draft)
  const input = (key, value) => { const next = { ...draft, [key]: value }; setDraft(next); const patch = parseRow(entry, row, next); change(patch || {}, true) }
  return <div className={`ga-set ${row.done ? 'ga-set-done' : ''}`}><span className="ga-set-number">{index + 1}</span><div className="ga-set-inputs">{fields.map(field => <label key={field.key}><span>{field.key === 'w' ? unit : field.label}</span><input aria-label={`${field.label}, série ${index + 1}`} data-testid={`set-${field.key}-${entry.id}-${index}`} type="text" inputMode={field.integer ? 'numeric' : 'decimal'} value={draft[field.key]} onFocus={() => { focused.current = true }} onBlur={() => { focused.current = false }} onChange={event => input(field.key, event.target.value)} disabled={disabled} /></label>)}</div><button className="ga-tick" aria-label={row.done ? 'Série concluída' : 'Concluir série'} disabled={disabled || !parsed} onClick={() => toggle(parsed)} data-testid={`complete-set-${index}`}>{row.done ? '✓' : '○'}</button><button className="ga-remove-set" aria-label={`Remover série ${index + 1}`} onClick={remove} disabled={disabled}>×</button></div>
}

function Workout({ S, update, open, watch, command, ask, pause, finish, discard }) {
  const active = S.active
  const [now, setNow] = useState(Date.now())
  const [rest, setRest] = useState(90)
  const [inactivity, setInactivity] = useState(0)
  useEffect(() => { const timer = setInterval(() => setNow(Date.now()), 1000); return () => clearInterval(timer) }, [])
  useEffect(() => { if (!active || active.pausedAt) return; const latest = Math.max(active.start || now, active.gymappLastSetAt || 0, inactivity); if (now - latest > 15 * 60000) { setInactivity(now); ask('Já passaram 15 minutos sem uma série concluída. Queres terminar e guardar o treino?', () => finish()) } }, [Math.floor(now / 30000)])
  if (!active) return <Empty>O treino foi guardado. Consulta o separador Evolução.</Empty>
  const locked = protectedSession(active)
  const disabled = locked || !!active.pausedAt
  const patchSet = (exerciseIndex, setIndex, patch, clear = false) => update(draft => { const row = draft.active.entries[exerciseIndex].sets[setIndex]; Object.assign(row, patch); if (clear) row.done = false })
  const bindWatch = () => {
    const current = watch.current
    if (isRunningWatch(watch) && current.workoutID && current.workoutID !== active.id) { ask('O relógio está associado a outro treino. Não será alterado por esta sessão.', () => {}); return }
    const sessionID = isRunningWatch(watch) && current?.sessionID ? current.sessionID : (active.gymappWatchSessionId || id())
    ask(isRunningWatch(watch) ? 'Associar a sessão em curso no relógio a este treino?' : 'Iniciar uma sessão no Apple Watch para este treino?', async () => { update(draft => { draft.active.gymappWatchSessionId = sessionID }); await command(isRunningWatch(watch) ? 'associate' : 'start', { ...active, gymappWatchSessionId: sessionID }, sessionID) })
  }
  return <><h1>{active.name || 'Treino livre'}</h1><Card><div className="ga-section-title"><span className="ga-eyebrow ga-lime">{active.pausedAt ? 'EM PAUSA' : 'EM TREINO'}</span><strong className="ga-clock">{duration(elapsedMs(active, now))}</strong></div><div className="ga-metrics"><Metric value={completedCount(active)} label="séries concluídas" /><Metric value={number(sessionVolume(active, S))} label={`${unitOf(S)} de volume`} /></div>{active.gymappRestUntil > now && !active.pausedAt && <p className="ga-rest">◷ Descanso <strong>{Math.ceil((active.gymappRestUntil - now) / 1000)} s</strong></p>}</Card>
    <div className="ga-inline-actions"><Button onClick={pause}>{active.pausedAt ? '▶ Retomar' : 'Ⅱ Pausar'}</Button><label>Descanso<select value={rest} onChange={event => setRest(Number(event.target.value))}>{[30, 60, 90, 120, 180].map(n => <option key={n} value={n}>{n} s</option>)}</select></label></div>
    <WatchPanel watch={watch} biometrics={active.gymappBiometrics} now={now} compact />{watch.available && watch.installed && !watchFor(active, watch) && <Button onClick={bindWatch}>Associar Apple Watch a este treino</Button>}
    {locked && <p className="ga-warning">Este treino contém séries avançadas de uma versão anterior. Os valores ficam preservados e a gravação está bloqueada para evitar alterações incompletas.</p>}
    {(active.entries || []).map((entry, exerciseIndex) => <Card key={`${entry.id}-${exerciseIndex}`}><ExerciseRow exercise={lookup(entry.id)} open={open} /><div className="ga-workout-media"><Media ex={lookup(entry.id)} id={`active-${exerciseIndex}`} compact sayAs={nameFor(lookup(entry.id))} /></div>
      {(entry.sets || []).map((row, setIndex) => <SetEditor key={setIndex} entry={entry} row={row} index={setIndex} disabled={disabled} unit={unitOf(S)} change={(patch, clear) => patchSet(exerciseIndex, setIndex, patch, clear)} toggle={patch => update(draft => { const target = draft.active.entries[exerciseIndex].sets[setIndex]; Object.assign(target, patch); target.done = !target.done; if (target.done) { target.at = Date.now(); draft.active.gymappLastSetAt = Date.now(); draft.active.gymappRestUntil = Date.now() + rest * 1000 } })} remove={() => update(draft => { draft.active.entries[exerciseIndex].sets.splice(setIndex, 1) })} />)}
      <Button disabled={disabled} onClick={() => update(draft => { const rows = draft.active.entries[exerciseIndex].sets; const previous = rows[rows.length - 1]; rows.push({ ...(previous ? Object.fromEntries(fieldsFor(entry, previous).map(field => [field.key, previous[field.key] || 0])) : { w: 0, r: 10 }), done: false }) })}>＋ Adicionar série</Button><TextArea label="Notas deste exercício" value={entry.note || ''} disabled={locked} onChange={event => update(draft => { draft.active.entries[exerciseIndex].note = event.target.value })} /><Button danger disabled={disabled} onClick={() => ask('Remover este exercício e as suas séries do treino em curso?', () => update(draft => { draft.active.entries.splice(exerciseIndex, 1) }))}>Remover exercício</Button>
    </Card>)}
    <Button disabled={disabled} onClick={() => open({ type: 'catalogue', selected: active.entries.map(e => e.id), choose: exerciseId => update(draft => { if (!draft.active.entries.some(e => e.id === exerciseId)) draft.active.entries.push(sessionExercise(draft, exerciseId)) }) })}>＋ Adicionar exercício</Button>
    <TextArea label="Notas do treino" value={active.note || ''} disabled={locked} onChange={event => update(draft => { draft.active.note = event.target.value })} /><Button primary onClick={finish} disabled={locked || completedCount(active) === 0} data-testid="finish-workout">Terminar treino</Button><Button danger onClick={discard}>Descartar treino</Button><p className="ga-small ga-muted">A sessão é guardada a cada alteração. Podes sair e retomar. O descanso e o aviso de inatividade são apresentados com a aplicação aberta.</p>
  </>
}

function SetSummary({ entry, unit }) {
  return <div className="ga-set-summary">{(entry.sets || []).map((row, i) => <div key={i}><span>Série {i + 1}{row.done ? ' ✓' : ' · não concluída'}</span><strong>{protectedRow(row) ? 'Série avançada (dados preservados)' : fieldsFor(entry, row).map(field => `${number(row[field.key])} ${field.key === 'w' ? unit : field.label.toLowerCase()}`).join(' × ')}</strong>{protectedRow(row) && <pre>{JSON.stringify(row, null, 2)}</pre>}</div>)}</div>
}
function Progress({ S, open }) {
  const [date, setDate] = useState('')
  const workouts = (S.workouts || []).slice().sort((a, b) => (b.start || 0) - (a.start || 0))
  const filtered = date ? workouts.filter(w => w.d === date) : workouts
  const week = weekStats(S)
  const muscles = {}
  for (const w of week.workouts) for (const entry of w.entries || []) { const key = lookup(entry.id).tg || 'other'; muscles[key] = (muscles[key] || 0) + sessionVolume({ ...w, entries: [entry] }, S) }
  const volume = Object.values(muscles).reduce((a, b) => a + b, 0)
  return <><h1>Cada série conta.</h1><Card><p className="ga-eyebrow ga-lime">DESDE O PRIMEIRO DIA</p><div className="ga-metrics"><Metric value={workouts.length} label="treinos" /><Metric value={number(workouts.reduce((n, w) => n + sessionVolume(w, S), 0))} label={`${unitOf(S)} de volume`} /><Metric value={workouts.reduce((n, w) => n + completedCount(w), 0)} label="séries" /></div></Card><Card><h2>Foco da semana</h2>{volume > 0 ? Object.entries(muscles).filter(([, value]) => value > 0).sort((a, b) => b[1] - a[1]).map(([muscle, value]) => <div className="ga-muscle-volume" key={muscle}><span>{muscleLabel(muscle)}</span><strong>{Math.round(value / volume * 100)}%</strong><progress value={value} max={volume} /></div>) : <p className="ga-muted">Os treinos com carga registada mostram aqui a distribuição por músculo principal.</p>}<p className="ga-small ga-muted">Distribuição da carga registada, sem estimar o esforço de exercícios sem carga externa.</p></Card><h2>O teu histórico</h2><Field label="Filtrar por dia" type="date" value={date} onChange={event => setDate(event.target.value)} />{date && <Button onClick={() => setDate('')}>Mostrar todos os dias</Button>}{!filtered.length && <Empty>Ainda não existem treinos concluídos neste período.</Empty>}{filtered.map(w => <Card key={w.id}><button className="ga-card-link" onClick={() => open({ type: 'summary', workoutId: w.id })}><small>{dateOf(w)}</small><strong>{w.name || 'Treino'}</strong><span className="ga-history-line">{Math.floor(workoutDuration(w) / 60000)} min · {number(sessionVolume(w, S))} {unitOf(S)} · {completedCount(w)} séries</span>{w.prs?.length > 0 && <span className="ga-lime">♜ {w.prs.length} novo(s) recorde(s) de carga</span>}</button></Card>)}</>
}
function SessionDetail({ S, workoutId, open }) {
  const w = (S.workouts || []).find(item => item.id === workoutId)
  const [shareError, setShareError] = useState('')
  if (!w) return <Empty>Este treino não foi encontrado.</Empty>
  const share = async () => { const text = `${w.name || 'Treino'} · GymApp\n${dateOf(w)}\n${Math.floor(workoutDuration(w) / 60000)} min · ${number(sessionVolume(w, S))} ${unitOf(S)} · ${completedCount(w)} séries`; try { if (navigator.share) await navigator.share({ title: w.name || 'Treino', text }); else if (navigator.clipboard) { await navigator.clipboard.writeText(text); setShareError('Resumo copiado.') } else setShareError(text) } catch (error) { if (error.name !== 'AbortError') setShareError('Não foi possível partilhar o resumo.') } }
  return <><h1>Resumo do treino</h1><Card><p className="ga-eyebrow ga-lime">✓ TREINO CONCLUÍDO</p><h2>{w.name || 'Treino'}</h2><p className="ga-muted">{dateOf(w)}</p><div className="ga-metrics"><Metric value={Math.floor(workoutDuration(w) / 60000)} label="minutos" /><Metric value={number(sessionVolume(w, S))} label={`${unitOf(S)} de volume`} testId="summary-volume" /><Metric value={completedCount(w)} label="séries" testId="summary-sets" /></div></Card>{(w.prs || []).length > 0 && <Card><h2 className="ga-lime">Os teus novos recordes</h2>{w.prs.map(exerciseId => <p key={exerciseId}>{nameFor(lookup(exerciseId))} · maior carga</p>)}</Card>}{w.gymappE1Prs?.length > 0 && <Card><h2>Melhoria do 1RM estimado</h2>{w.gymappE1Prs.map(record => <p key={record.id}>{nameFor(lookup(record.id))}</p>)}</Card>}<WatchPanel biometrics={w.gymappBiometrics} now={Date.now()} history />{(w.entries || []).map((entry, index) => <Card key={`${entry.id}-${index}`}><button className="ga-exercise-title" onClick={() => open({ type: 'exercise', exerciseId: entry.id })}>{nameFor(lookup(entry.id))} ↗</button><SetSummary entry={entry} unit={unitOf(S)} />{entry.note && <p className="ga-muted">{entry.note}</p>}</Card>)}{w.note && <Card><h2>Notas</h2><p>{w.note}</p></Card>}<Button onClick={share}>Partilhar resumo</Button>{shareError && <p role="status">{shareError}</p>}</>
}

function WatchPanel({ watch, biometrics, now = Date.now(), compact, history }) {
  if (history && !biometrics) return null
  const stale = !biometrics?.measuredAt || now - biometrics.measuredAt > 60000
  const status = value => value == null ? 'Por confirmar' : value ? 'Sim' : 'Não'
  return <Card className={compact ? 'ga-watch-compact' : ''}><h2>Apple Watch</h2>{!history && <>{watch?.available ? <><div className="ga-status-row"><span>Relógio emparelhado</span><strong>{status(watch.paired)}</strong></div><div className="ga-status-row"><span>Aplicação instalada</span><strong>{status(watch.installed)}</strong></div><div className="ga-status-row"><span>Contacto imediato</span><strong>{status(watch.reachable)}</strong></div></> : <p className="ga-muted">{watch?.notice || 'A ligação ao relógio não está disponível nesta compilação ou neste navegador.'}</p>}{watch?.notice && watch.available && <p className="ga-small ga-muted">{watch.notice}</p>}</>}{biometrics ? <><div className="ga-metrics">{biometrics.bpm != null && <Metric value={number(biometrics.bpm)} label={stale || history ? 'último pulso · bpm' : 'pulso recente · bpm'} />}{biometrics.averageBpm != null && <Metric value={number(biometrics.averageBpm)} label="média · bpm" />}{biometrics.maxBpm != null && <Metric value={number(biometrics.maxBpm)} label="máximo · bpm" />}{biometrics.activeEnergyKcal != null && <Metric value={number(biometrics.activeEnergyKcal)} label="energia ativa estimada · kcal" />}</div>{biometrics.measuredAt && <p className="ga-small ga-muted">Amostra de {new Date(biometrics.measuredAt).toLocaleString('pt-PT')}{stale && !history ? ' · leitura desatualizada' : ''}.</p>}<p className="ga-small ga-muted">Dados associados a esta sessão pelo relógio; não constituem validação independente do treino.</p></> : <p className="ga-small ga-muted">Ainda sem dados cardíacos associados a este treino. Não são estimados batimentos nem calorias.</p>}{!history && !compact && <p className="ga-small ga-muted">Incluir a aplicação Watch no IPA não garante que o instalador a provisione com a conta gratuita. O registo no telefone funciona de forma independente.</p>}</Card>
}

function Profile({ watch, ask }) {
  const [snapshot, setSnapshot] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [editor, setEditor] = useState(null)
  const [date, setDate] = useState(day())
  const [saving, setSaving] = useState(false)
  const [exporting, setExporting] = useState(false)
  const [exportNotice, setExportNotice] = useState('')
  const load = async () => { setLoading(true); setError(''); try { const result = await readProfile(); if (!result?.profile || !Array.isArray(result.measurements) || !Array.isArray(result.foods)) throw new Error('Os dados do perfil não ficaram disponíveis. Tenta novamente.'); setSnapshot(result) } catch (failure) { setError(failure.message || 'Não foi possível abrir o perfil.') } finally { setLoading(false) } }
  useEffect(() => { load() }, [])
  const save = async next => { setSaving(true); setError(''); try { const result = await saveProfile(next); if (!result?.profile) throw new Error('A aplicação não confirmou a gravação.'); setSnapshot(result); setEditor(null) } catch (failure) { setError(failure.message || 'Não foi possível guardar.'); throw failure } finally { setSaving(false) } }
  const exportCopy = async () => {
    setExporting(true); setError(''); setExportNotice('')
    try {
      const currentProfile = await readProfile()
      const backup = buildBackup(useStore.getState().S, currentProfile)
      const json = JSON.stringify(backup, null, 2)
      const filename = `GymApp-${backup.exportedAt.replace(/[:.]/g, '-')}.json`
      const { nativePlatform, shareExport } = await import('./mobile.js')
      if (await nativePlatform()) {
        // The original fork helper writes UTF-8 to Directory.Cache and opens the OS share sheet.
        await shareExport(json, filename)
        setExportNotice('Cópia preparada. A gravação depende do destino escolhido na folha de partilha.')
      } else {
        const url = URL.createObjectURL(new Blob([json], { type: 'application/json;charset=utf-8' }))
        const link = document.createElement('a')
        link.href = url; link.download = filename; document.body.appendChild(link); link.click(); link.remove()
        setTimeout(() => URL.revokeObjectURL(url), 30000)
        setExportNotice('Transferência da cópia iniciada.')
      }
    } catch (failure) { setError(failure.message || 'Não foi possível preparar a cópia de dados.') }
    finally { setExporting(false) }
  }
  if (loading) return <p role="status">A abrir medições e alimentação…</p>
  if (!snapshot) return <><h1>Perfil</h1><p role="alert">{error}</p><Button onClick={load}>Tentar novamente</Button></>
  const measurements = snapshot.measurements.slice().sort((a, b) => b.date - a.date)
  const foods = snapshot.foods.filter(food => day(new Date(food.date)) === date)
  const total = foods.reduce((n, food) => n + food.calories, 0)
  const goal = snapshot.profile.calorieGoal || 0
  return <><h1>O teu progresso,<br />à tua medida.</h1><div className="ga-inline-actions"><Button primary onClick={() => setEditor('measurement')}>＋ Registar medição</Button><Button primary onClick={() => setEditor('food')}>＋ Registar refeição</Button></div><Card><h2>Os teus objetivos</h2><div className="ga-metrics"><Metric value={measurements[0] ? number(measurements[0].weight) : '—'} label="peso atual · kg" /><Metric value={snapshot.profile.goalWeightKG ? number(snapshot.profile.goalWeightKG) : '—'} label="objetivo · kg" /><Metric value={snapshot.profile.heightCM ? number(snapshot.profile.heightCM) : '—'} label="altura · cm" /></div><Button onClick={() => setEditor('goals')}>Editar objetivos</Button></Card>
    {error && <p className="ga-error-text" role="alert">{error}</p>}{editor && <ProfileForm key={editor} kind={editor} snapshot={snapshot} date={date} saving={saving} cancel={() => setEditor(null)} save={save} />}
    <Card><h2>Cópia dos teus dados</h2><p className="ga-small ga-muted">Exporta planos, treinos, medições, alimentação e objetivos guardados num único ficheiro JSON. Não copia os ficheiros locais de fotografias ou vídeos. A cópia contém dados pessoais: guarda-a num local privado.</p><Button onClick={exportCopy} disabled={saving || exporting} data-testid="export-backup">{exporting ? 'A preparar cópia…' : 'Exportar cópia'}</Button>{exportNotice && <p className="ga-small ga-muted" role="status">{exportNotice}</p>}</Card>
    <h2>Medições</h2>{!measurements.length && <Empty>Regista o primeiro peso e a cintura para acompanhares a evolução.</Empty>}{measurements.map(item => <Card key={item.id}><strong>{new Date(item.date).toLocaleDateString('pt-PT')}</strong><p>{number(item.weight)} kg{item.waist ? ` · cintura ${number(item.waist)} cm` : ''}</p><Button danger onClick={() => ask('Eliminar esta medição?', () => save({ ...snapshot, measurements: snapshot.measurements.filter(value => value.id !== item.id) }))}>Eliminar medição</Button></Card>)}
    <h2>Calorias e alimentação</h2><Field label="Dia" type="date" value={date} onChange={event => setDate(event.target.value)} /><Card><div className="ga-metrics"><Metric value={total} label="kcal registadas" testId="food-total" /><Metric value={goal || '—'} label="meta diária · kcal" /></div>{goal > 0 && <><progress value={Math.min(total, goal)} max={goal} /><p className="ga-muted">{total > goal ? `${total - goal} kcal acima da meta definida.` : `${goal - total} kcal até à meta definida.`}</p></>}<p className="ga-small ga-muted">Meta definida por ti. As calorias de exercício não são descontadas automaticamente.</p></Card>{!foods.length && <Empty>Ainda não existem refeições registadas neste dia.</Empty>}{foods.map(food => <Card key={food.id}><strong>{food.name}</strong><p>{food.calories} kcal</p><Button danger onClick={() => ask(`Eliminar o registo «${food.name}»?`, () => save({ ...snapshot, foods: snapshot.foods.filter(item => item.id !== food.id) }))}>Eliminar refeição</Button></Card>)}<WatchPanel watch={watch} /><p className="ga-small ga-muted">GymApp · fork não comercial de openGym. Código GNU AGPL v3. Demonstrações © Aliaksandr Makatserchyk, Gym visual; media de 180 px mantidos inalterados com o aviso de licença original.</p>
  </>
}

function ProfileForm({ kind, snapshot, date, saving, cancel, save }) {
  const [values, setValues] = useState(() => kind === 'goals' ? { height: snapshot.profile.heightCM ? String(snapshot.profile.heightCM) : '', goal: snapshot.profile.goalWeightKG ? String(snapshot.profile.goalWeightKG) : '', calories: snapshot.profile.calorieGoal ? String(snapshot.profile.calorieGoal) : '' } : { date: date || day(), weight: '', waist: '', name: '', calories: '' })
  const [error, setError] = useState('')
  const input = key => ({ value: values[key], onChange: event => setValues(previous => ({ ...previous, [key]: event.target.value })) })
  const submit = async event => {
    event.preventDefault(); setError('')
    try {
      const next = clone(snapshot)
      if (kind === 'goals') {
        const height = values.height.trim() ? decimal(values.height, { min: 50, max: 260 }) : 0
        const goal = values.goal.trim() ? decimal(values.goal, { min: 20, max: 500 }) : 0
        const calories = values.calories.trim() ? decimal(values.calories, { integer: true, min: 1, max: 20000 }) : 0
        if ([height, goal, calories].some(value => value == null)) throw new Error('Confirma a altura, o objetivo de peso e a meta calórica. Podes deixar campos por definir.')
        next.profile = { ...next.profile, heightCM: height, goalWeightKG: goal, calorieGoal: calories }
      } else {
        const timestamp = new Date(`${values.date}T12:00:00`).getTime()
        if (!Number.isFinite(timestamp)) throw new Error('Escolhe uma data válida.')
        if (kind === 'measurement') {
          const weight = decimal(values.weight, { min: 20, max: 500 })
          const waist = values.waist.trim() ? decimal(values.waist, { min: 20, max: 400 }) : undefined
          if (weight == null || waist === null) throw new Error('Indica um peso válido e, se quiseres, a medida da cintura.')
          next.measurements.push({ id: id(), date: timestamp, weight, ...(waist != null ? { waist } : {}) })
        } else {
          const calories = decimal(values.calories, { integer: true, min: 0, max: 20000 })
          if (!values.name.trim() || values.name.trim().length > 200 || calories == null) throw new Error('Indica o nome da refeição e as calorias da porção consumida.')
          next.foods.push({ id: id(), date: timestamp, name: values.name.trim(), calories })
        }
      }
      await save(next)
    } catch (failure) { setError(failure.message || 'Não foi possível guardar o registo.') }
  }
  return <form className="ga-profile-form" onSubmit={submit}><h2>{kind === 'goals' ? 'Objetivos pessoais' : kind === 'measurement' ? 'Nova medição' : 'Registar refeição'}</h2>{kind !== 'goals' && <Field label="Data" type="date" {...input('date')} />}{kind === 'measurement' && <><Field label="Peso · kg" type="text" inputMode="decimal" {...input('weight')} data-testid="measurement-weight" /><Field label="Cintura · cm (opcional)" type="text" inputMode="decimal" {...input('waist')} /></>}{kind === 'food' && <Field label="Alimento ou refeição" type="text" maxLength={200} {...input('name')} />}{kind === 'goals' && <><Field label="Altura · cm (opcional)" type="text" inputMode="decimal" {...input('height')} /><Field label="Peso pretendido · kg (opcional)" type="text" inputMode="decimal" {...input('goal')} /></>}{kind !== 'measurement' && <Field label={kind === 'goals' ? 'Meta diária · kcal (opcional)' : 'Calorias da porção · kcal'} type="text" inputMode="numeric" {...input('calories')} />}{error && <p role="alert" className="ga-error-text">{error}</p>}<div className="ga-inline-actions"><Button type="submit" primary disabled={saving}>{saving ? 'A guardar…' : 'Guardar'}</Button><Button type="button" disabled={saving} onClick={cancel}>Cancelar</Button></div></form>
}
