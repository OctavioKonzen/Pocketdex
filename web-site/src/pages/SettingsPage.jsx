import { m } from 'framer-motion'
import { useEffect, useState } from 'react'
import { Button, Icon, Modal, PageHeader } from '../components/ui'
import { getLatestRelease, RELEASES_URL } from '../lib/appRelease'
import { changePassword, deleteAccount, errorMessage, sendConfirmationLink, usesGoogle, useAuth } from '../lib/auth'
import AccountAvatar from '../components/AccountAvatar'
import LanguagePicker from '../components/LanguagePicker'
import PokeIcon from '../components/PokeIcon'
import PokemonPicker from '../components/PokemonPicker'
import { championUnlocked, DAILY_THEME, shinyUnlocked, themeColor, themeIdOf } from '../lib/pokemonTheme'
import { t } from '../lib/i18n'
import { installSite, useCanInstall } from '../lib/install'
import { dayKey, weekKey } from '../lib/league'
import { pixCode, pixEnabled, PIX } from '../lib/pix'
import { useStore } from '../lib/store'
import { SPRITE_MOTIONS, TEXT_SIZES, usePrefs } from '../lib/prefs'
import { logout, pauseSync, resumeSync } from '../lib/sync'
import { applyVolume } from '../lib/battleSound'

export default function SettingsPage() {
  const theme = useStore((s) => s.theme)
  const setTheme = useStore((s) => s.setTheme)
  const clearCollections = useStore((s) => s.clearCollections)
  // O Início do seu jeito (o mesmo da conta no app): aqui, mostrar ou esconder o Pokémon do dia.
  const home = useStore((s) => s.home)
  const setHome = useStore((s) => s.setHome)
  const dailyOn = !(home?.hidden ?? []).includes('daily')
  const setDaily = (on) => setHome({ order: home?.order ?? [], hidden: on ? (home?.hidden ?? []).filter((x) => x !== 'daily') : [...new Set([...(home?.hidden ?? []), 'daily'])] })
  const textSize = usePrefs((s) => s.textSize)
  const setTextSize = usePrefs((s) => s.setTextSize)
  const pokeballAnimation = usePrefs((s) => s.pokeballAnimation)
  const setPokeballAnimation = usePrefs((s) => s.setPokeballAnimation)
  const backgroundAnimation = usePrefs((s) => s.backgroundAnimation)
  const animatedSprites = usePrefs((s) => s.animatedSprites)
  const setAnimatedSprites = usePrefs((s) => s.setAnimatedSprites)
  const setBackgroundAnimation = usePrefs((s) => s.setBackgroundAnimation)
  const battleSounds = usePrefs((s) => s.battleSounds)
  const textSpeed = usePrefs((s) => s.textSpeed)
  const setTextSpeed = usePrefs((s) => s.setTextSpeed)
  const battleAnims = usePrefs((s) => s.battleAnims)
  const setBattleAnims = usePrefs((s) => s.setBattleAnims)
  const setBattleSounds = usePrefs((s) => s.setBattleSounds)
  const battleMusic = usePrefs((s) => s.battleMusic)
  const setBattleMusic = usePrefs((s) => s.setBattleMusic)
  const musicVolume = usePrefs((s) => s.musicVolume ?? 0.5)
  const setMusicVolume = usePrefs((s) => s.setMusicVolume)
  const uiSounds = usePrefs((s) => s.uiSounds !== false)
  const setUiSounds = usePrefs((s) => s.setUiSounds)
  const vibration = usePrefs((s) => s.vibration !== false)
  const setVibration = usePrefs((s) => s.setVibration)
  const amieTest = usePrefs((s) => s.amieTest)
  const setAmieTest = usePrefs((s) => s.setAmieTest)
  const battleStyle = usePrefs((s) => s.battleStyle)
  const setBattleStyle = usePrefs((s) => s.setBattleStyle)
  const [confirm, setConfirm] = useState(false)
  const [message, setMessage] = useState('')
  const user = useAuth((s) => (s.status === 'signedIn' ? s.user : null))

  return (
    <div className="mx-auto max-w-2xl">
      <PageHeader eyebrow="Conta" title="Configurações" subtitle="Personalize sua experiência no PocketDex." />
      <div className="space-y-3">
        {user && (
          <Section title="Conta" icon="👤" summary="Conta e senha" color="#2196F3">
            <Row
              leading={<AccountAvatar size={48} />}
              title={user.name}
              text={user.email}
            >
              <Button color="#e53935" onClick={logout}>
                Sair
              </Button>
            </Row>
            <ChangePasswordCard />
          </Section>
        )}

        <Section title="Aparência" icon="🎨" summary="Tema, tema de Pokémon, idioma e texto" color="#9333EA">
          <Row title="Tema" text="Automático segue o tema do aparelho.">
            <Choice
              value={theme}
              onChange={setTheme}
              options={[
                { key: 'light', label: 'Claro' },
                { key: 'dark', label: 'Escuro' },
                { key: 'system', label: 'Automático' },
              ]}
            />
          </Row>
          <Row title="Tema de Pokémon" text="O site fica na cor do Pokémon e o desenho dele aparece no fundo. Vale no app também.">
            <PokemonThemeChoice />
          </Row>
          <ChampionRow />
          <Row title="Idioma" text="Nomes dos Pokémon e descrições também mudam.">
            <LanguagePicker />
          </Row>
          <Row title="Tamanho do texto" text="Aumenta letras e botões em todo o site.">
            <Choice value={textSize} onChange={setTextSize} options={TEXT_SIZES} />
          </Row>
        </Section>

        <Section title="Animações e sprites" icon="✨" summary="Pokébola, sprites, sons e vibração" color="#0EA5E9">
          <Row title="Animação da Pokébola" text="O Pokémon sai da Pokébola ao abrir os detalhes.">
            <Switch on={pokeballAnimation} onChange={setPokeballAnimation} label="Animação da Pokébola" />
          </Row>
          <Row title="Pokémon do dia no Início" text="O cartão com o Pokémon do dia em cima da Pokédex. Vale no app também (lá, em Editar no Início).">
            <Switch on={dailyOn} onChange={setDaily} label="Pokémon do dia no Início" />
          </Row>
          <Row title="Pokébola girando no fundo" text="Uma Pokébola clarinha gira devagar atrás das páginas.">
            <Switch on={backgroundAnimation} onChange={setBackgroundAnimation} label="Pokébola girando no fundo" />
          </Row>
          {/* Sprites (estilo Black & White): se eles se mexem. */}
          <Row title="Movimento dos sprites" text="Animados: os Pokémon se mexem. Parados: ficam no primeiro quadro, no estilo escolhido.">
            <Choice value={animatedSprites ? 'on' : 'off'} onChange={(v) => setAnimatedSprites(v === 'on')} options={SPRITE_MOTIONS} />
          </Row>
          <Row title="Sons da interface" text="Um toque curtinho nos botões, ao abrir a Bolsa e ao trocar de aba, e o grito ao abrir um Pokémon.">
            <Switch on={uiSounds} onChange={setUiSounds} label="Sons da interface" />
          </Row>
          <Row title="Vibração" text="O celular vibra no golpe crítico, no supereficaz, na captura, na insígnia e na evolução.">
            <Switch on={vibration} onChange={setVibration} label="Vibração" />
          </Row>
        </Section>

        {/* Batalha: o estilo, os efeitos e a música (sintetizados, lib/battleSound.js). */}
        <Section title="Batalha" icon="⚔️" summary="Estilo, efeitos sonoros e música" color="#EF4444">
          <Row title="Estilo da batalha" text="Troca: quando o Pokémon do adversário desmaia, pergunta se você quer trocar. Fixo: como no competitivo, sem a pergunta.">
            <Choice value={battleStyle} onChange={setBattleStyle} options={[{ key: 'shift', label: 'Troca' }, { key: 'set', label: 'Fixo' }]} />
          </Row>
          <Row title="Velocidade do texto" text="Quanto tempo cada fala da batalha fica na caixa de texto (tocar sempre passa).">
            <Choice value={textSpeed} onChange={setTextSpeed} options={[{ key: 'slow', label: 'Lenta' }, { key: 'normal', label: 'Normal' }, { key: 'fast', label: 'Rápida' }]} />
          </Row>
          <Row title="Animações de golpe" text="A câmera e os efeitos de cada golpe, de status e da Poké Ball. Desligadas, a batalha anda mais rápido.">
            <Switch on={battleAnims} onChange={setBattleAnims} label="Animações de golpe" />
          </Row>
          <Row title="Efeitos sonoros" text="Golpes, Poké Ball, desmaio, atributos e a fanfarra da vitória.">
            <Switch on={battleSounds} onChange={setBattleSounds} label="Efeitos sonoros" />
          </Row>
          <Row title="Música" text="Músicas chiptune originais na batalha e no mapa do Pokelike (uma por região).">
            <Switch on={battleMusic} onChange={setBattleMusic} label="Música" />
            {battleMusic && (
              <label className="flex w-full items-center gap-2 text-muted" data-testid="music-volume">
                <span aria-hidden>🔉</span>
                <input
                  type="range" min={0} max={100} step={10} value={Math.round(musicVolume * 100)} aria-label={t('Volume da música')}
                  onChange={(e) => { setMusicVolume(Number(e.target.value) / 100); applyVolume() }}
                  className="w-full accent-sky-500"
                />
                <span aria-hidden>🔊</span>
              </label>
            )}
          </Row>
        </Section>

        {/* Recursos em teste (desligados de início). Igual ao app. */}
        <Section title="Em teste" icon="🧪" summary="Recursos novos para experimentar" color="#A855F7">
          <Row title="Pokémon-Amie (teste)" text="No Pokelike, em TIME > OPÇÕES: acaricie o Pokémon e dê um Poké Puff (um por andar) para ganhar amizade.">
            <Switch on={amieTest} onChange={setAmieTest} label="Pokémon-Amie (teste)" />
          </Row>
        </Section>

        <Section title="Dados e sobre" icon="ℹ️" summary="Dados salvos, o app Android e apoiar o projeto" color="#10B981">
          <Row
            title="Dados salvos"
            text={user ? 'Favoritos, times e treinos ficam salvos na sua conta (app e site).' : 'Favoritos, times e treinos ficam salvos neste navegador.'}
          >
            <Button color="#e53935" onClick={() => setConfirm(true)}>
              Limpar
            </Button>
          </Row>
          {message && <p className="text-center text-green-400">{message}</p>}
          <AndroidAppCard />
          <InstallSiteCard />
          {pixEnabled() && <SupportCard />}
        </Section>

        {user && (
          <Section title="Zona de perigo" icon="⚠️" summary="Excluir a conta" color="#B71C1C">
            <DeleteAccountCard />
          </Section>
        )}
        <p className="text-center text-sm text-muted">PocketDex · Site feito em JavaScript (React) com dados gerados em Python.</p>
      </div>

      <Modal open={confirm} onClose={() => setConfirm(false)} title="Limpar dados">
        <p>Isso apaga seus favoritos, times e treinos. Continuar?</p>
        <div className="mt-5 flex justify-end gap-3">
          <button type="button" onClick={() => setConfirm(false)} className="cursor-pointer px-4 text-muted">
            Cancelar
          </button>
          <Button
            color="#e53935"
            onClick={() => {
              clearCollections()
              setMessage('Favoritos, times e treinos apagados.')
              setConfirm(false)
            }}
          >
            Limpar
          </Button>
        </div>
      </Modal>
    </div>
  )
}

/** Grupo de configurações com título. */
/** O fundo de campeão: liberado ao entrar no Hall da Fama (traços e brilho dourados). */
function ChampionRow() {
  const unlocked = championUnlocked(useStore((s) => s.league))
  const on = useStore((s) => s.themeChampion)
  const setOn = useStore((s) => s.setThemeChampion)
  return (
    <Row title="🏆 Fundo de campeão" text={unlocked ? 'Brilho dourado e os traços do desenho em ouro.' : 'Entre no Hall da Fama (vença a Liga de uma região) para liberar.'}>
      {unlocked ? <Switch on={on && unlocked} onChange={setOn} label="Fundo de campeão" /> : <Icon name="trophy" className="text-muted" />}
    </Row>
  )
}

/** O Pokémon do tema: o atual, escolher outro e voltar ao padrão. */
function PokemonThemeChoice() {
  const raw = useStore((s) => s.themePokemon)
  const daily = raw === DAILY_THEME
  const id = themeIdOf(raw)
  const setId = useStore((s) => s.setThemePokemon)
  const unlocked = shinyUnlocked(useStore((s) => s.league), id)
  const shiny = useStore((s) => s.themeShiny) && unlocked
  const setShiny = useStore((s) => s.setThemeShiny)
  const [open, setOpen] = useState(false)
  const [color, setColor] = useState(null)
  useEffect(() => {
    let live = true
    if (id) themeColor(id, shiny).then((c) => live && setColor(c))
    return () => {
      live = false
    }
  }, [id, shiny])
  const shown = id ? color : null
  return (
    <div className="flex flex-wrap items-center gap-3" data-testid="theme-pokemon">
      <span className="grid h-16 w-16 place-items-center rounded-2xl border-2" style={{ borderColor: shown ?? 'var(--line)', background: shown ? `${shown}33` : 'transparent' }}>
        {id ? <PokeIcon id={id} shiny={shiny} className="h-14 w-14" /> : <Icon name="pokeball" className="text-muted" />}
      </span>
      <Button color={shown ?? '#0EA5E9'} onClick={() => setOpen(true)}>{id ? 'Trocar' : 'Escolher Pokémon'}</Button>
      {!daily && <Button color="#F59E0B" onClick={() => setId(DAILY_THEME)} data-testid="theme-daily">📅 {t('Pokémon do dia')}</Button>}
      {id ? <Button color="#546E7A" onClick={() => setId(0)}>Padrão</Button> : null}
      {daily && <span className="w-full text-xs text-muted" data-testid="theme-daily-on">📅 {t('O tema muda sozinho todo dia para o Pokémon do dia.')}</span>}
      {id ? (
        unlocked ? (
          <label className="flex cursor-pointer items-center gap-2 text-sm font-semibold" data-testid="theme-shiny">
            <input type="checkbox" checked={shiny} onChange={(e) => setShiny(e.target.checked)} />✨ {t('Versão shiny')}
          </label>
        ) : (
          <span className="w-full text-xs text-muted">✨ {t('Capture ele shiny no Pokelike para liberar a versão shiny do tema.')}</span>
        )
      ) : null}
      <PokemonPicker open={open} onClose={() => setOpen(false)} onPick={(p) => { setId(p.id); setOpen(false) }} title="Tema de Pokémon" />
    </div>
  )
}

/** Grupo de configurações: o título (com ícone e o que tem dentro) abre e fecha a seção; começa fechada. Igual ao app. */
function Section({ title, icon, summary, color, children }) {
  const [open, setOpen] = useState(false)
  return (
    <section>
      <button type="button" onClick={() => setOpen(!open)} aria-expanded={open} data-testid={`settings-section-${title}`}
        className="flex w-full cursor-pointer items-center gap-3 rounded-2xl bg-card p-4 text-left shadow ring-1 ring-line">
        <span className="grid h-10 w-10 shrink-0 place-items-center rounded-xl text-xl" style={{ background: `${color}2e` }}>{icon}</span>
        <span className="min-w-0 flex-1">
          <span className="block font-bold">{t(title)}</span>
          <span className="block text-xs text-muted">{t(summary)}</span>
        </span>
        <span className={`text-muted transition-transform ${open ? 'rotate-180' : ''}`}>▾</span>
      </button>
      {open && <div className="mt-3 space-y-3">{children}</div>}
    </section>
  )
}

/** Uma configuração: título, explicação e o controle à direita. */
function Row({ leading, title, text, children }) {
  return (
    <div className="flex flex-wrap items-center justify-between gap-4 rounded-2xl bg-card p-5 shadow">
      {/* Sem espaço (celular), o controle desce para baixo do texto. */}
      <div className="flex min-w-0 flex-[1_1_16rem] items-center gap-4">
        {leading}
        <div className="min-w-0">
          <div className="font-bold break-words">{title}</div>
          {text && <div className="text-sm break-words text-muted">{text}</div>}
        </div>
      </div>
      {children}
    </div>
  )
}

/** Botões lado a lado para escolher uma opção. */
function Choice({ value, onChange, options }) {
  return (
    <div className="flex rounded-full bg-surface p-1">
      {options.map((o) => (
        <button
          key={o.key}
          type="button"
          aria-pressed={value === o.key}
          onClick={() => onChange(o.key)}
          className={`cursor-pointer rounded-full px-3.5 py-1.5 text-sm font-semibold transition ${value === o.key ? 'bg-sky-500 text-white shadow' : 'text-muted hover:text-text'}`}
        >
          {o.label}
        </button>
      ))}
    </div>
  )
}

function Switch({ on, onChange, label }) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={on}
      aria-label={label}
      onClick={() => onChange(!on)}
      className={`relative h-8 w-14 shrink-0 cursor-pointer rounded-full transition-colors ${on ? 'bg-sky-500' : 'bg-gray-400'}`}
    >
      <m.span layout className="absolute top-1 h-6 w-6 rounded-full bg-white shadow" style={{ left: on ? 28 : 4 }} />
    </button>
  )
}

/** Instalar o site como app (computador, iPhone ou Android sem o APK). */
function InstallSiteCard() {
  const canInstall = useCanInstall()
  if (!canInstall) return null
  return (
    <div className="flex flex-wrap items-center justify-between gap-4 rounded-2xl bg-card p-5 shadow">
      <div className="flex items-center gap-4">
        <img src={`${import.meta.env.BASE_URL}icons/icon-192.png`} alt="" className="h-12 w-12 shrink-0 rounded-2xl" />
        <div>
          <div className="font-bold">Instalar o site</div>
          <div className="text-sm text-muted">Abre em janela própria, com ícone, e funciona até sem internet.</div>
        </div>
      </div>
      <Button onClick={installSite}>Instalar</Button>
    </div>
  )
}

/** Download do app Android (APK), com a versão mais recente. */
function AndroidAppCard() {
  const [release, setRelease] = useState(undefined)
  useEffect(() => {
    getLatestRelease().then(setRelease)
  }, [])
  return (
    <div className="rounded-2xl bg-card p-5 shadow">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div className="flex items-center gap-4">
          <span className="grid h-12 w-12 shrink-0 place-items-center rounded-2xl bg-[#3DDC84] text-[#073042]">
            <Icon name="android" size={28} />
          </span>
          <div>
            <div className="font-bold">App para Android</div>
            <div className="text-sm text-muted">
              {release === undefined
                ? 'Procurando a última versão...'
                : release
                  ? `Versão ${release.version} · ${release.sizeMb} MB · ${release.date}`
                  : 'A primeira versão ainda vai ser publicada.'}
            </div>
          </div>
        </div>
        {release ? (
          <a href={release.url} className="flex items-center gap-2 rounded-xl bg-[#3DDC84] px-5 py-2.5 font-bold text-[#073042] shadow-md transition hover:scale-105">
            <Icon name="download" size={20} /> Baixar APK
          </a>
        ) : null}
      </div>
      <p className="mt-3 text-sm text-muted">
        Entre com a mesma conta do site: favoritos, times, treinos e recordes aparecem nos dois. No celular, abra o arquivo baixado e
        permita instalar apps desta fonte. As próximas versões são avisadas e instaladas pelo próprio app.{' '}
        {release?.url32 && (
          <>
            Celular muito antigo (32 bits)?{' '}
            <a href={release.url32} className="underline hover:text-text">
              Baixe esta versão
            </a>
            .{' '}
          </>
        )}
        <a href={RELEASES_URL} className="underline hover:text-text" target="_blank" rel="noreferrer">
          Todas as versões
        </a>
      </p>
    </div>
  )
}

/** Pix para apoiar o projeto (QR Code e "copia e cola"). */
function SupportCard() {
  const [qr, setQr] = useState(null)
  const [copied, setCopied] = useState('')
  const code = pixCode()

  useEffect(() => {
    import('qrcode').then((QR) => QR.toDataURL(code, { margin: 1, width: 360 })).then(setQr).catch(() => {})
  }, [code])

  const copy = async (text, what) => {
    try {
      await navigator.clipboard.writeText(text)
      setCopied(what)
      setTimeout(() => setCopied(''), 1800)
    } catch {
      setCopied('')
    }
  }

  return (
    <div className="rounded-2xl bg-card p-5 shadow" style={{ borderLeft: '6px solid #32BCAD' }}>
      <div className="flex flex-wrap items-center gap-5">
        {qr && <img src={qr} alt="QR Code do Pix" className="h-36 w-36 rounded-xl bg-white p-1" />}
        <div className="min-w-0 flex-1">
          <div className="font-bold">💚 Apoie o PocketDex</div>
          <p className="mt-1 text-sm text-muted">
            O PocketDex é gratuito e sem anúncios. Se ele te ajuda, uma contribuição por Pix (de qualquer valor) ajuda a manter o projeto.
          </p>
          <p className="mt-2 text-sm">
            Chave: <b className="break-all">{PIX.key}</b>
          </p>
          <div className="mt-3 flex flex-wrap gap-2">
            <Button color="#32BCAD" onClick={() => copy(code, 'code')}>
              {copied === 'code' ? 'Copiado!' : 'Copiar Pix copia e cola'}
            </Button>
            <Button color="#546E7A" onClick={() => copy(PIX.key, 'key')}>
              {copied === 'key' ? 'Copiada!' : 'Copiar chave'}
            </Button>
          </div>
        </div>
      </div>
    </div>
  )
}

/** Apaga a conta e todos os dados dela (senha atual, ou link no e-mail para contas Google). */
function DeleteAccountCard() {
  const [open, setOpen] = useState(false)
  const [google, setGoogle] = useState(false)
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  const openModal = async () => {
    setGoogle(await usesGoogle())
    setPassword('')
    setError('')
    setInfo('')
    setOpen(true)
  }

  const [info, setInfo] = useState('')
  const sendLink = async () => {
    setBusy(true)
    setError('')
    try {
      await sendConfirmationLink('delete')
      setInfo('Mandamos um link para o e-mail da conta. Abra o link (confira também o spam) para confirmar a exclusão.')
    } catch (e) {
      setError(errorMessage(e))
    }
    setBusy(false)
  }

  const run = async () => {
    if (google) return sendLink()
    setBusy(true)
    setError('')
    const stats = useStore.getState().stats ?? {}
    pauseSync()
    try {
      await deleteAccount({
        password,
        weeks: [...(stats.weeks ?? []), weekKey()],
        days: [...(stats.days ?? []), dayKey()],
      })
      setOpen(false)
    } catch (e) {
      resumeSync()
      setError(errorMessage(e))
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="flex flex-wrap items-center justify-between gap-4 rounded-2xl bg-card p-5 shadow">
      <div>
        <div className="font-bold">Excluir conta</div>
        <div className="text-sm text-muted">Apaga para sempre sua conta, seus dados e suas posições nos rankings.</div>
      </div>
      <Button color="#b71c1c" onClick={openModal}>
        Excluir
      </Button>
      <Modal open={open} onClose={() => !busy && setOpen(false)} title="Excluir conta">
        <p>
          Isso apaga <b>para sempre</b> sua conta, favoritos, times, treinos, recordes, conquistas e suas linhas nos rankings. No app e no
          site. Não dá para desfazer.
        </p>
        {google ? (
          <p className="mt-3 text-sm text-muted">Para confirmar, vamos mandar um link para o e-mail da sua conta Google.</p>
        ) : (
          <input
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            placeholder="Digite sua senha para confirmar"
            className="mt-4 w-full rounded-xl bg-surface px-4 py-3 outline-none focus:ring-2 focus:ring-red-500"
          />
        )}
        {info && !error && <p className="mt-3 text-sm text-green-400">{info}</p>}
        {error && <p className="mt-3 text-sm text-red-400">{error}</p>}
        <div className="mt-5 flex justify-end gap-3">
          <button type="button" onClick={() => setOpen(false)} disabled={busy} className="cursor-pointer px-4 text-muted">
            {info ? 'Fechar' : 'Cancelar'}
          </button>
          <Button color="#b71c1c" onClick={run} disabled={busy || (!google && !password)}>
            {google ? (busy ? 'Enviando...' : info ? 'Reenviar link' : 'Enviar link de confirmação') : busy ? 'Excluindo...' : 'Excluir para sempre'}
          </Button>
        </div>
      </Modal>
    </div>
  )
}

/** Trocar senha: senha atual (conta com e-mail) ou link no e-mail (conta Google). */
function ChangePasswordCard() {
  const [open, setOpen] = useState(false)
  const [google, setGoogle] = useState(false)
  const [current, setCurrent] = useState('')
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [info, setInfo] = useState('')

  const openModal = async () => {
    setGoogle(await usesGoogle())
    setCurrent('')
    setPassword('')
    setConfirm('')
    setError('')
    setInfo('')
    setOpen(true)
  }

  const run = async () => {
    setError('')
    if (!google) {
      if (password.length < 6) return setError('A senha precisa ter pelo menos 6 caracteres.')
      if (password !== confirm) return setError('As senhas não são iguais.')
    }
    setBusy(true)
    try {
      if (google) {
        await sendConfirmationLink('password')
        setInfo('Mandamos um link para o e-mail da conta. Abra o link (confira também o spam) para escolher a senha.')
      } else {
        await changePassword({ current, password })
        setInfo('Senha trocada!')
        setTimeout(() => setOpen(false), 1200)
      }
    } catch (e) {
      setError(errorMessage(e))
    }
    setBusy(false)
  }

  const input = 'mt-3 w-full rounded-xl bg-surface px-4 py-3 outline-none focus:ring-2 focus:ring-sky-400'
  return (
    <div className="flex flex-wrap items-center justify-between gap-4 rounded-2xl bg-card p-5 shadow">
      <div>
        <div className="font-bold">Trocar senha</div>
        <div className="text-sm text-muted">Com a senha atual, ou por um link no e-mail se você entra com Google.</div>
      </div>
      <Button color="#546E7A" onClick={openModal}>
        Trocar
      </Button>
      <Modal open={open} onClose={() => !busy && setOpen(false)} title="Trocar senha">
        {google ? (
          <p className="text-sm text-muted">Você entra com Google. Vamos mandar um link para o seu e-mail; abrindo, você cria ou troca a senha.</p>
        ) : (
          <>
            <input type="password" value={current} onChange={(e) => setCurrent(e.target.value)} autoComplete="current-password" placeholder="Senha atual" className={input} />
            <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} autoComplete="new-password" placeholder="Nova senha" className={input} />
            <input type="password" value={confirm} onChange={(e) => setConfirm(e.target.value)} autoComplete="new-password" placeholder="Confirmar nova senha" className={input} />
          </>
        )}
        {info && !error && <p className="mt-3 text-sm text-green-400">{info}</p>}
        {error && <p className="mt-3 text-sm text-red-400">{error}</p>}
        <div className="mt-5 flex justify-end gap-3">
          <button type="button" onClick={() => setOpen(false)} disabled={busy} className="cursor-pointer px-4 text-muted">
            {info ? 'Fechar' : 'Cancelar'}
          </button>
          <Button color="#2196f3" onClick={run} disabled={busy || (!google && (!current || !password))}>
            {busy ? 'Aguarde...' : google ? (info ? 'Reenviar link' : 'Enviar link') : 'Trocar senha'}
          </Button>
        </div>
      </Modal>
    </div>
  )
}
