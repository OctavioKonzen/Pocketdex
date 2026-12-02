# Gera docs/eventos_cidades.txt: o que tem em cada cidade e na rota até ela, jogo por jogo.
# Uso: python3 tool/eventos_cidades.py
import json, os, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB = os.path.join(ROOT, 'assets', 'database')
d = json.load(open(os.path.join(DB, 'factory.json')))
names = {p['id']: p['name'].replace('-', ' ').title() for p in json.load(open(os.path.join(DB, 'pokemon.json')))}
cities = d['routes']['cities']; feats = d['routes']['features']
nm = lambda i: names.get(int(i), f'#{i}') if str(i).lstrip('-').isdigit() else str(i).replace('evo:', '').replace('tm:', 'TM ').replace('-', ' ').title()
TOWN = {'village': 'vila pequena', 'port': 'porto', 'metro': 'metrópole', 'snow': 'cidade de neve', 'mountain': 'cidade de montanha', 'island': 'ilha',
        'old': 'cidade histórica', 'forest': 'cidade na floresta', 'flower': 'cidade de flores', 'desert': 'cidade do deserto',
        'industrial': 'cidade industrial', 'water': 'cidade sobre a água', 'volcano': 'cidade de vulcão', 'league': 'Liga Pokémon'}
KEYS = {'bicycle': 'Bicycle', 'old-rod': 'Old Rod', 'good-rod': 'Good Rod', 'super-rod': 'Super Rod', 'ss-ticket': 'S.S. Ticket', 'silph-scope': 'Silph Scope',
        'poke-flute': 'Poké Flute', 'squirt-bottle': 'Squirt Bottle', 'poke-radar': 'Poké Radar'}
BIOME = {'grass': 'mato', 'forest': 'floresta', 'mountain': 'montanha', 'cave': 'caverna', 'beach': 'praia', 'water': 'mar', 'desert': 'deserto',
         'snow': 'neve', 'swamp': 'pântano', 'city': 'cidade', 'volcano': 'vulcão', 'ruins': 'ruínas'}
WATER = {'sea': 'mar', 'lake': 'lago', 'river': 'rio', 'pond': 'lagoa'}
CITY_KINDS = {'gym', 'elite', 'champion', 'villain', 'rival'}
L = []
L += ['POCKETDEX — OS EVENTOS DE CADA CIDADE, EM TODAS AS REGIÕES', '=' * 72, '',
      'TODA CIDADE TEM (o sorteio de cada caminho: Comum 64% · Raro 25% · Épico 10% · Lendário 1%):',
      '  COMUM ... 🛒 Poké Mart (uso único) · 🏥 Centro Pokémon (uso único) · 🧢 Treinador · 🌿 Pokémon selvagem · ❓ Evento',
      '  RARO .... 💪 Treinador forte · 🔁 Troca · 🧳 Comerciante viajante (uso único) · 🎪 Missão da Funfest',
      '  ÉPICO ... 🏆 Torneio relâmpago (1× por região) · 🎀 Concurso Pokémon · ❔ Ovo misterioso (em ~30% das cidades)',
      '  SEMPRE .. 🦴 Laboratório, quando você tem um fóssil (até reviver)',
      '  (Lendário: nenhum na cidade; cai para Épico.)',
      '',
      'ABAIXO: O QUE É SÓ DAQUELA CIDADE (entra no sorteio como RARO, ou aparece sempre, até ser usado):',
      '  🏡 Creche · 🔁 Troca do morador · 🏬 Loja de departamentos · 🎰 Game Corner · 🧓 Casa do tutor (RAROS)',
      '  🎁 Presente da cidade (SEMPRE, até pegar)',
      '  🕳️ Lugares para entrar (nas bifurcações da cidade, dez andares e um chefe) · ⛴️ Balsa (portos e ilhas, com o S.S. Ticket)',
      '  🎒 Ao chegar: itens-chave que a cidade dá', '']
for g in d['bosses']:
    seen = []
    for l in g['leaders']:
        c = l.get('city')
        if not c or c in seen or l.get('kind') not in CITY_KINDS: continue
        seen.append(c)
    if not seen: continue
    L += ['', '#' * 72, f"{g['region'].upper()} — {g['game']}", '#' * 72]
    for c in seen:
        key = next((k for k in (f"{g['game']}:{c}", f"{g['region']}:{c}", c) if k in feats), c)
        f = feats.get(key, {}); info = cities.get(key) or cities.get(c)
        town = f.get('town')
        if town == 'league':
            L += ['', f'► {c} (Liga Pokémon): Elite dos Quatro e Campeão em sequência; sem os eventos de cidade.']
            continue
        L += ['', f"► {c}" + (f' ({TOWN.get(town, town)})' if town else '')]
        rows = []
        # A rota até a cidade.
        if info and len(info) > 1 and info[1]: rows.append(f'  ROTA    🛤️ {info[1]}' + (f' ({BIOME.get(info[0], info[0])})' if info[0] else ''))
        if info and len(info) > 2 and info[2]: rows.append(f'  ROTA    🕳️ {info[2][0]} (lugar do caminho)')
        if f.get('water'): rows.append(f"  ROTA    🎣 Pesca e Surf ({WATER.get(f['water'], f['water'])})")
        if f.get('fall'): rows.append('  ROTA    🌊 Cachoeira (Waterfall)')
        if f.get('cycling'): rows.append('  ROTA    🚲 Ciclovia: a Bicicleta vale 2 andares')
        if f.get('blocker'): rows.append(f"  ROTA    💤 {nm(f['blocker']['id'])} dormindo no caminho (precisa de {KEYS.get(f['blocker']['item'], f['blocker']['item'])})")
        if f.get('safari'): rows.append(f"  ROTA    🦒 {f['safari']}")
        if f.get('routeLegend'): rows.append(f"  ROTA    🐉 {nm(f['routeLegend'])} na rota para a Liga")
        for place, mon in (f.get('legends') or {}).items():
            shiny = isinstance(mon, dict) and mon.get('shiny')
            rows.append(f"  LENDA   🐉 {'✨ ' if shiny else ''}{nm(mon['id'] if isinstance(mon, dict) else mon)}{' (sempre shiny)' if shiny else ''} em {place.replace('-', ' ').title()}")
        for place, k in (f.get('keys') or {}).items(): rows.append(f"  CHAVE   🔑 {place.replace('-', ' ').title()} pede {KEYS.get(k, k)}")
        if f.get('daycare'): rows.append('  RARO    🏡 Creche')
        if f.get('trade'):
            t = f['trade']; rows.append(f"  RARO    🔁 Troca do morador: ele quer {nm(t[0])} e dá {nm(t[1])}" if len(t) >= 2 else f"  RARO    🔁 Troca do morador: {nm(t[0])}")
        if f.get('store'):
            s = f['store']; rows.append(f"  RARO    🏬 {s['name']}: " + ', '.join(nm(x) for x in s.get('stock', [])[:12]) + (' ...' if len(s.get('stock', [])) > 12 else ''))
        if f.get('corner'):
            co = f['corner']; rows.append(f"  RARO    🎰 {co['name']}: prêmios " + ', '.join(f'{nm(p)} ({n} fichas)' for p, n in co.get('prizes', [])))
        if f.get('tutors'):
            rows.append('  RARO    🧓 Casa do tutor: ' + ' e '.join({'deleter': 'Move Deleter', 'reminder': 'Move Reminder'}.get(x, x) for x in f['tutors']))
        for gift in f.get('gifts', []):
            what = ('ovo misterioso: ' + ', '.join(nm(x) for x in gift['odd']) + ' (às vezes shiny)') if gift.get('odd') else ' ou '.join(nm(x) for x in gift.get('choose', [])) if gift.get('choose') else nm(gift.get('id'))
            extra = (' (ovo)' if gift.get('egg') and not gift.get('odd') else '') + (f" — depois de {gift['after'].replace('-', ' ').title()}" if gift.get('after') else '')
            rows.append(f'  SEMPRE  🎁 Presente: {what}{extra}')
        places = (info[3] if info and len(info) > 3 else []) or []
        for p in places:
            need = (f.get('needs') or {}).get(re.sub(r'[^a-z0-9]+', '-', p[0].lower()))
            rows.append(f'  LUGAR   🕳️ {p[0]}' + (f' (precisa de {KEYS.get(need, need)})' if need else ''))
        if town in ('port', 'island'): rows.append('  LUGAR   ⛴️ Balsa (com o S.S. Ticket)')
        if any(l.get('city') == c and l.get('kind') == 'villain' for l in g['leaders']): rows.append('  LUGAR   🦹 Base da equipe vilã (antes do líder)')
        for k in f.get('arrive', []): rows.append(f'  CHEGADA 🎒 Ganha {KEYS.get(k, k)}')
        for place, item in (f.get('rewards') or {}).items(): rows.append(f"  PRÊMIO  🏅 Vencendo {place.replace('-', ' ').title()}: {nm(item)}")
        for place, mons in (f.get('museum') or {}).items(): rows.append(f"  PRÊMIO  🦴 Vencendo {place.replace('-', ' ').title()}: um fóssil revivido ({', '.join(nm(m) for m in mons)})")
        L += rows if rows else ['  (só os eventos de toda cidade)']
open(os.path.join(ROOT, 'docs', 'eventos_cidades.txt'), 'w').write('\n'.join(L) + '\n')
print(len(L), 'linhas')
