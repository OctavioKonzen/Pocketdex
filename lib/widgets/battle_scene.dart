// lib/widgets/battle_scene.dart
//
// O cenário da batalha: o campo clássico (faixas e duas bases) nas cores do
// lugar, com o que tem nele desenhado atrás: prédios na cidade, árvores na
// floresta, estalactites na caverna, ondas no mar, montanhas, vulcão, neve,
// torre, nuvens. O clima muda as cores do céu e do chão. Igual ao site
// (web-site/src/components/BattleScene.jsx).

import 'dart:math';

import 'package:flutter/material.dart';

import '../services/local_database.dart';
import 'pokemon_sprite.dart';

/// Os lugares que têm imagem (sprites/battle/<lugar>.webp, feitas por tool/battle_backgrounds.py, sem as bases: PlatformBase
/// põe uma embaixo de cada Pokémon) e a versão de cada clima (sprites/battle-weather/<lugar>-sun/rain/sand/snow.webp, no
/// site): Sunny Day, Rain Dance... mudam o cenário. Igual ao site.
/// Os ginásios (um por tipo: o do líder), as salas dos Campeões (uma por região) e as bases das equipes vilãs. Igual ao site.
const gymTypes = ['normal', 'fire', 'water', 'grass', 'electric', 'ice', 'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug', 'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy'];
const championRegions = ['kanto', 'johto', 'hoenn', 'sinnoh', 'unova', 'kalos', 'alola', 'galar', 'paldea'];
const villainBases = ['rocket', 'aqua', 'magma', 'galactic', 'plasma', 'flare', 'skull', 'aether', 'star'];
final _indoor = [for (final t in gymTypes) 'gym-$t', for (final t in gymTypes) 'elite-$t', for (final r in championRegions) 'champion-$r', for (final b in villainBases) 'base-$b'];
final sceneImages = ['grass', 'forest', 'water', 'beach', 'underwater', 'swamp', 'sewer', 'cave', 'icecave', 'mountain', 'desert', 'volcano', 'snow', 'city', 'sky', 'tower', 'gym', 'league', 'center', 'ruins', 'flowers', 'plant', 'crystal', 'dunes', 'bamboo', 'temple', 'lavacave', 'poisoncave', 'seacave', 'waterfall', 'store', 'casino', 'school', 'stage', 'subway', 'ship', 'bridge', 'park', 'museum', 'silph', 'radio', 'seafoam', 'lake', 'library', 'mansion', 'space', 'lab', 'observatory', 'coldstorage', 'dojo', 'dragonsden', 'spearpillar', 'origin', 'burnedtower', 'lighthouse', 'skypillar', 'whirl', 'lakeside', 'acuity', 'hotel', 'wildarea', 'town-village', 'town-port', 'town-metro', 'town-snow', 'town-mountain', 'town-island', 'town-old', 'town-forest', 'town-flower', 'town-desert', 'town-industrial', 'town-water', 'town-volcano', 'town-league', ..._indoor];
String _usable(String scene) => sceneImages.contains(scene) || BattleScenePainter.colors.containsKey(scene) ? scene : 'grass';

/// De onde vêm as versões do clima (o site; não vão no APK).
const weatherSite = 'https://octaviokonzen.github.io/Pocketdex';

/// O clima na imagem (o granizo usa a de neve).
const _weatherImage = {'sun': 'sun', 'rain': 'rain', 'sand': 'sand', 'hail': 'snow', 'snow': 'snow'};
const _outdoor = ['grass', 'forest', 'water', 'beach', 'swamp', 'cave', 'icecave', 'lavacave', 'poisoncave', 'seacave', 'mountain', 'desert', 'volcano', 'snow', 'city', 'sky', 'ruins', 'flowers', 'dunes', 'bamboo'];
/// O cenário da batalha: o do lugar (a rota da Battle Factory, o ginásio, a Liga) ou, numa batalha comum, um sorteado. Igual ao site.
String battleScene(String scene, int? seed) => _usable(scene.isNotEmpty ? scene : _outdoor[(seed ?? 0).abs() % _outdoor.length]);

/// Líder de ginásio no ginásio; Elite dos Quatro e Campeão na Liga.
String? sceneOfBoss(String? kind) => kind == 'gym' ? 'gym' : kind == 'elite' || kind == 'champion' || kind == 'league' ? 'league' : null;

/// As bases dos dois lados (cx, cy, rx, ry) no campo (160 × 100). bw: como no
/// Black & White, iguais às das imagens; senão, o campo de antes.
const _platforms = {
  false: ([120.0, 45.0, 32.0, 8.0], [38.0, 91.0, 42.0, 12.0]),
  true: ([122.0, 40.0, 38.0, 6.5], [74.0, 80.0, 84.0, 20.0]),
};

/// O tamanho na batalha pela altura do Pokémon (decímetros), como nos jogos: um Joltik bem pequeno, um Charizard quase do
/// tamanho do espaço e os gigantes ocupando tudo. Igual ao site (battleScale).
/// O Pokémon que segue você, ao lado do treinador, na altura de verdade: a da espécie perto de uma pessoa de
/// personDm (o Pikachu, de 4 dm, chega a um quarto do treinador; o Koraidon, de 25, a uma vez e meia). Quem é grande
/// demais para o campo deixa a cena menor (o treinador junto, até followMin), sem cortar. k: o tamanho da cena (o do
/// treinador); scale: o do Pokémon na caixa dele. [stand]: AnimatedSprites.standOf. Igual ao site.
const personDm = 16;
const followMin = 0.35;

/// O treinador na cidade, menor que o da batalha (o Pokémon ao lado aparece melhor).
const followPerson = 0.75;

/// O Pokémon perto do treinador: os grandes na altura de verdade; os pequenos maiores que a conta (raiz), para dar para
/// ver (o Mudkip, de 4 dm, fica com metade do treinador em vez de um quarto). Igual ao site.
double followRatio(num? height) {
  final r = (height ?? 10) / personDm;
  return r >= 1 ? r.toDouble() : max(0.45, sqrt(r));
}

({double k, double scale}) followerFit(num? height, List<double> stand) {
  final w = max(stand[0], 0.01), h = max(stand[1], 0.01);
  // A altura do treinador, em caixas do Pokémon (nearPerson, na escala da cidade).
  final person = 0.95 * battleScale(personDm) * followPerson;
  final want = person * followRatio(height);
  // Cabe no campo: até 0,95 caixa de altura e 1,3 de largura (um pouco por trás do treinador).
  final room = min(0.95, 1.3 * h / w);
  final k = max(followMin, min(1.0, room / want));
  // Mesmo com a cena no mínimo, o Pokémon não passa do campo (o Wailord fica do tamanho que cabe).
  return (k: k, scale: min(want * k, room) / (0.95 * h));
}

double battleScale(num? height) => sqrt((height ?? 10) / 20).clamp(0.3, 1.0).toDouble();

/// A altura de uma pessoa (~16 dm) na mesma escala dos Pokémon, num campo de largura [w]: lá atrás (a caixa do Pokémon
/// de lá tem w*0,26) e na frente (a do seu, w*0,58). Treinador, vendedor e Enfermeira ficam do tamanho certo perto
/// de um Pikachu ou de um Charizard. Igual ao site.
double farPerson(double w) => w * 0.26 * 0.95 * battleScale(16);
double nearPerson(double w) => w * 0.58 * 0.95 * battleScale(16);

/// Onde ficam os pés do adversário em cada lugar (fração da altura do campo): um pouco para dentro do chão de cada cenário
/// (tool/battle_backgrounds.py, foe_feet), para a base dele ficar no chão e não voando. Igual ao site.
const groundFeet = <String, double>{'grass': 0.487, 'forest': 0.527, 'water': 0.487, 'beach': 0.508, 'underwater': 0.527, 'swamp': 0.487, 'sewer': 0.54, 'cave': 0.519, 'icecave': 0.519, 'mountain': 0.492, 'desert': 0.495, 'volcano': 0.5, 'snow': 0.487, 'city': 0.506, 'sky': 0.45, 'tower': 0.527, 'gym': 0.527, 'league': 0.527, 'center': 0.527, 'ruins': 0.497, 'flowers': 0.487, 'plant': 0.532, 'crystal': 0.522, 'dunes': 0.497, 'bamboo': 0.527, 'temple': 0.54, 'lavacave': 0.519, 'poisoncave': 0.519, 'seacave': 0.519, 'waterfall': 0.527, 'store': 0.527, 'casino': 0.527, 'school': 0.527, 'stage': 0.527, 'subway': 0.527, 'ship': 0.535, 'bridge': 0.527, 'park': 0.527, 'museum': 0.527, 'silph': 0.527, 'radio': 0.527, 'seafoam': 0.508, 'lake': 0.492, 'library': 0.527, 'mansion': 0.527, 'space': 0.527, 'lab': 0.527, 'observatory': 0.527, 'coldstorage': 0.527, 'dojo': 0.527, 'dragonsden': 0.506, 'spearpillar': 0.514, 'origin': 0.519, 'burnedtower': 0.527, 'lighthouse': 0.527, 'skypillar': 0.522, 'whirl': 0.506, 'lakeside': 0.492, 'acuity': 0.492, 'hotel': 0.527, 'wildarea': 0.487, 'town-village': 0.522, 'town-port': 0.554, 'town-metro': 0.508, 'town-snow': 0.522, 'town-mountain': 0.522, 'town-island': 0.522, 'town-old': 0.527, 'town-forest': 0.522, 'town-flower': 0.514, 'town-desert': 0.522, 'town-industrial': 0.527, 'town-water': 0.514, 'town-volcano': 0.522, 'town-league': 0.527};

/// A distância do pé do adversário até a borda de baixo do campo (fração), para o "bottom" da caixa dele.
double foeBottom(String scene) => 1 - (groundFeet[scene] ?? (_indoor.contains(scene) ? 0.527 : 0.45));

/// Largura da base (fração da caixa do Pokémon) pelo tamanho dele. Igual ao site (baseWidth).
double baseWidth(double scale) => 0.55 + 0.85 * scale;

/// As alturas já lidas do banco (id → decímetros).
final battleHeights = <int, num>{};

/// Lê a altura de quem vai aparecer (a forma: Mega, Gigantamax...) e avisa quando chegar.
void loadBattleHeight(int id, VoidCallback onLoaded) {
  if (battleHeights.containsKey(id)) return;
  LocalDatabase.instance.pokemonRow(id).then((row) {
    final h = row?['height'] as num?;
    if (h == null) return;
    battleHeights[id] = h;
    onLoaded();
  });
}

/// A proporção (altura/largura) das imagens das bases (sprites/battle/<lugar>-base-<foe|mine>.webp).
const _baseAspect = {'foe': 32 / 128, 'mine': 86 / 272};

/// A base embaixo do Pokémon (com a cor do chão do lugar): o meio dela nos pés dele e a largura pelo tamanho dele. Vai
/// dentro da caixa (quadrada) do Pokémon, num Stack sem cortar, antes dele. Igual ao site (PlatformBase).
class PlatformBase extends StatefulWidget {
  const PlatformBase({super.key, required this.scene, required this.side, required this.id});
  final String scene, side;
  final int id;

  @override
  State<PlatformBase> createState() => _PlatformBaseState();
}

class _PlatformBaseState extends State<PlatformBase> {
  @override
  void initState() {
    super.initState();
    loadBattleHeight(widget.id, () => mounted ? setState(() {}) : null);
  }

  @override
  void didUpdateWidget(covariant PlatformBase old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) loadBattleHeight(widget.id, () => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) {
    if (!sceneImages.contains(widget.scene)) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      final size = box.maxWidth;
      final w = size * baseWidth(battleScale(battleHeights[widget.id]));
      final h = w * _baseAspect[widget.side]!;
      return Stack(clipBehavior: Clip.none, children: [
        Positioned(
          key: ValueKey('base-${widget.side}'),
          left: (size - w) / 2,
          top: size * 0.975 - h / 2,
          width: w,
          height: h,
          child: Image.asset('assets/database/sprites/battle/${widget.scene}-base-${widget.side}.webp',
              fit: BoxFit.fill, filterQuality: FilterQuality.none, errorBuilder: (_, __, ___) => const SizedBox()),
        ),
      ]);
    });
  }
}

/// Um Pokémon parado no campo (as telas da Battle Factory): do tamanho dele (pela altura), em cima da base dele, no
/// mesmo lugar da batalha. Vai num Positioned quadrado.
class StageMon extends StatefulWidget {
  const StageMon({super.key, required this.id, this.shiny = false, this.back = false, this.base = true, required this.scene, this.scale, this.variant = ''});
  final int id;

  /// A forma do sprite (a letra do Unown, o padrão do Vivillon).
  final String variant;
  final bool shiny, back;

  /// Com a base embaixo (fora da batalha, andando com você: sem).
  final bool base;

  /// O tamanho (null: o da batalha, pela altura). Andando com você: o de followerFit.
  final double? scale;
  final String scene;

  @override
  State<StageMon> createState() => _StageMonState();
}

class _StageMonState extends State<StageMon> {
  @override
  void initState() {
    super.initState();
    loadBattleHeight(widget.id, () => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
        if (widget.base) PlatformBase(scene: widget.scene, side: widget.back ? 'mine' : 'foe', id: widget.id),
        Transform.scale(
          scale: widget.scale ?? battleScale(battleHeights[widget.id]),
          alignment: Alignment.bottomCenter,
          // Sem a base (andando com você): o tamanho normal da figura, como fora da batalha (na batalha, a animação
          // inteira cabe na caixa e quem é largo, como o Koraidon, encolhe). Igual ao site.
          child: PokemonSprite(widget.id, shiny: widget.shiny, variant: widget.variant, back: widget.back, fill: 0.95, alignBottom: true, battle: widget.base),
        ),
      ]);
}

/// O fundo da batalha no estilo Black & White: a imagem do lugar (se tiver) ou o desenho com as bases nos mesmos lugares.
/// A sombra do Pokémon na batalha (como no Black & White 2: o desenho dele, escuro e deitado no chão): quanto ela escurece
/// pelo lugar, pelo clima e pela hora. Debaixo d'água, nenhuma; no sol forte, mais forte; à noite, mais fraca. Igual ao site.
double shadowAlpha(String scene, [String weather = '', int? hour]) {
  if (scene == 'underwater') return 0;
  if (weather == 'sun') return 0.5;
  final now = hour ?? DateTime.now().hour;
  final open = BattleBackdrop._nightScenes.contains(scene);
  if (open && (now >= 19 || now < 6)) return 0.18;
  if (open && (now < 8 || now >= 17)) return 0.28;
  return 0.36;
}

/// Quão forte está a luz da hora (0 a 1), mudando aos poucos pelos minutos: o entardecer começa fraco e vai alaranjando
/// até a noite; a noite chega e vai embora mais clara; o amanhecer some aos poucos até o dia. Igual ao site (skyStrength).
double skyStrength(int hour, int minute) {
  final m = hour * 60 + minute;
  double ramp(int from, int to, double a, double b) => a + (m - from) / (to - from) * (b - a);
  if (m >= 17 * 60 && m < 19 * 60) return ramp(17 * 60, 19 * 60, 0.35, 1);
  if (m >= 19 * 60 && m < 20 * 60) return ramp(19 * 60, 20 * 60, 0.6, 1);
  if (m >= 5 * 60 && m < 6 * 60) return ramp(5 * 60, 6 * 60, 1, 0.6);
  if (m >= 6 * 60 && m < 8 * 60) return ramp(6 * 60, 8 * 60, 1, 0.35);
  return 1;
}

class BattleBackdrop extends StatelessWidget {
  const BattleBackdrop({super.key, required this.scene, this.weather = '', this.hour});
  final String scene, weather;

  /// A hora do dia (para os testes); sem ela, a do relógio.
  final int? hour;

  @override
  Widget build(BuildContext context) {
    if (!sceneImages.contains(scene)) return CustomPaint(painter: BattleScenePainter(scene: scene, weather: weather, bw: true), size: Size.infinite);
    // A versão do clima (quem chama troca com AnimatedSwitcher quando o golpe muda o clima).
    final sky = _weatherImage[weather];
    // Pixel art (256×192, como no DS): ampliada sem suavizar.
    final base = Image.asset('assets/database/sprites/battle/$scene.webp',
        fit: BoxFit.fill, width: double.infinity, height: double.infinity, filterQuality: FilterQuality.none,
        errorBuilder: (_, __, ___) => CustomPaint(painter: BattleScenePainter(scene: scene, weather: weather, bw: true), size: Size.infinite));
    // À noite (pelo relógio de quem joga), os lugares abertos ficam escuros e azulados.
    final now = hour ?? DateTime.now().hour;
    // A força da luz da hora muda aos poucos pelos minutos (com a hora dos testes, na hora cheia).
    final light = skyStrength(now, hour == null ? DateTime.now().minute : 0);
    if (_nightScenes.contains(scene) && (now >= 19 || now < 6)) {
      return Stack(fit: StackFit.expand, children: [
        _withWeather(base, sky),
        IgnorePointer(
            child: Opacity(
                opacity: light,
                child: const DecoratedBox(
                    key: ValueKey('night-tint'),
                    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x9E080E34), Color(0x6B101848)]))))),
        // E as estrelas no céu (piscando) e a lua. Igual ao site.
        const IgnorePointer(child: FractionallySizedBox(alignment: Alignment.topCenter, heightFactor: 0.45, child: _NightStars(key: ValueKey('night-stars')))),
        IgnorePointer(
          child: Align(
            alignment: const Alignment(0.8, -0.88),
            child: FractionallySizedBox(
              widthFactor: 0.06,
              child: AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  key: const ValueKey('night-moon'),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(center: Alignment(-0.25, -0.25), colors: [Color(0xFFFFFDF0), Color(0xFFF5ECC8), Color(0xFFE6D9A8)], stops: [0, 0.6, 1]),
                    boxShadow: [BoxShadow(color: const Color(0x73FFF8DC), blurRadius: 12, spreadRadius: 4)],
                  ),
                ),
              ),
            ),
          ),
        ),
      ]);
    }
    // Lá dentro, com janela para fora: a luz muda de leve com a hora (sem estrelas nem lua). Igual ao site.
    if (_windowScenes.contains(scene) && (now >= 17 || now < 8)) {
      final night = now >= 19 || now < 6;
      return Stack(fit: StackFit.expand, children: [
        _withWeather(base, sky),
        IgnorePointer(
            child: ColoredBox(
                key: ValueKey(night ? 'night-tint' : now < 8 ? 'dawn-tint' : 'dusk-tint'),
                color: night ? const Color(0x610E1230) : now < 8 ? const Color(0x2EFFB4C8) : const Color(0x33FF8C3C))),
      ]);
    }
    // No amanhecer (6h–8h), luz rosada; no entardecer (17h–19h), alaranjada. Igual ao site.
    if (_nightScenes.contains(scene) && (now < 8 || now >= 17)) {
      return Stack(fit: StackFit.expand, children: [
        _withWeather(base, sky),
        IgnorePointer(
            child: Opacity(
                opacity: light,
                child: DecoratedBox(
                    key: ValueKey(now < 8 ? 'dawn-tint' : 'dusk-tint'),
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: now < 8 ? const [Color(0x66FFA0BE), Color(0x26FFC8AA)] : const [Color(0x73FF6E28), Color(0x4D963C6E)]))))),
      ]);
    }
    return _withWeather(base, sky);
  }

  /// Os lugares fechados com janela (ou teto aberto) para fora: lá dentro, a luz muda de leve com a hora. Igual ao site.
  static const _windowScenes = ['school', 'silph', 'lighthouse', 'library', 'burnedtower'];

  /// Os lugares abertos que escurecem à noite (as dunas e o Spear Pillar já são desenhados de noite). Igual ao site.
  static const _nightScenes = ['bridge', 'park', 'ship', 'grass', 'forest', 'water', 'beach', 'swamp', 'mountain', 'desert', 'volcano', 'snow', 'city', 'sky', 'ruins', 'flowers', 'bamboo', 'lake', 'lakeside', 'acuity', 'wildarea', 'skypillar', 'town-village', 'town-port', 'town-metro', 'town-snow', 'town-mountain', 'town-island', 'town-old', 'town-forest', 'town-flower', 'town-desert', 'town-industrial', 'town-water', 'town-volcano', 'town-league'];

  Widget _withWeather(Widget base, String? sky) {
    if (sky == null) return base;
    // As versões do clima não vão no APK (fica menor): vêm do site; até chegar (ou sem internet), a normal.
    return Stack(fit: StackFit.expand, children: [
      base,
      Image.network('$weatherSite/sprites/battle-weather/$scene-$sky.webp',
          fit: BoxFit.fill,
          filterQuality: FilterQuality.none,
          frameBuilder: (_, child, frame, sync) => AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 600), child: child),
          errorBuilder: (_, __, ___) => const SizedBox.shrink()),
    ]);
  }
}

class BattleScenePainter extends CustomPainter {
  const BattleScenePainter({this.scene = 'grass', this.weather = '', this.bw = false});
  final String scene, weather;
  final bool bw;

  /// As cores de cada lugar: [céu, chão, base escura, base clara]. 'grass' é o campo de sempre.
  static const colors = <String, List<int>>{
    'grass': [0xFFB9E6BD, 0xFFEDF9C8, 0xFF7EBA62, 0xFFA9D57B],
    'forest': [0xFF9FD39A, 0xFFD3EBB4, 0xFF4F8A3C, 0xFF6FAE4F],
    'water': [0xFF9FDCFF, 0xFF5FB4E8, 0xFF2F74B5, 0xFF5AA0DC],
    'cave': [0xFF5B5147, 0xFFA89C8A, 0xFF6B5F52, 0xFF8A7D6D],
    'mountain': [0xFFC9D3DC, 0xFFE7E2D4, 0xFF8F8A80, 0xFFABA497],
    'volcano': [0xFFF3B38A, 0xFFF7D9B5, 0xFFB4532A, 0xFFD0743E],
    'city': [0xFFC7D2FE, 0xFFE2E8F0, 0xFF94A3B8, 0xFFB6C2D1],
    'snow': [0xFFDBEAFE, 0xFFF8FAFC, 0xFFA5C3DD, 0xFFCFE0EF],
    'tower': [0xFFA78BFA, 0xFFDDD6FE, 0xFF7C6BA8, 0xFF9D8CC9],
    'sky': [0xFFBAE6FD, 0xFFF0F9FF, 0xFFCBD5E1, 0xFFE2E8F0],
    'center': [0xFFFBCFE8, 0xFFFDF2F8, 0xFFF472B6, 0xFFF9A8D4],
    'over': [0xFF94A3B8, 0xFFCBD5E1, 0xFF64748B, 0xFF94A3B8],
  };
  static const _weather = <String, List<int>>{
    'rain': [0xFFA1BAC4, 0xFFD6E3D6],
    'sun': [0xFFFFE4A1, 0xFFE8F6B6],
    'sand': [0xFFD1BD96, 0xFFEEE2AD],
    'hail': [0xFFBACBD8, 0xFFEEF5E3],
    'snow': [0xFFBACBD8, 0xFFEEF5E3],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final c = (colors[scene] ?? colors['grass']!).map(Color.new).toList();
    final sky = (_weather[weather] ?? [c[0].toARGB32(), c[1].toARGB32()]).map(Color.new).toList();
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky).createShader(rect));
    final sx = size.width / 160, sy = size.height / 100;
    // Coordenadas do campo (160 × 100), como no SVG do site.
    Paint fill(int color, [double opacity = 1]) => Paint()..color = Color(color).withValues(alpha: opacity);
    void box(double x, double y, double w, double h, Paint p) => canvas.drawRect(Rect.fromLTWH(x * sx, y * sy, w * sx, h * sy), p);
    void oval(double cx, double cy, double rx, double ry, Paint p) =>
        canvas.drawOval(Rect.fromCenter(center: Offset(cx * sx, cy * sy), width: rx * 2 * sx, height: ry * 2 * sy), p);
    void poly(List<double> pts, Paint p) {
      final path = Path()..moveTo(pts[0] * sx, pts[1] * sy);
      for (var i = 2; i < pts.length; i += 2) {
        path.lineTo(pts[i] * sx, pts[i + 1] * sy);
      }
      canvas.drawPath(path..close(), p);
    }

    switch (scene) {
      case 'city':
        const blocks = [[0, 14, 22], [16, 10, 30], [28, 16, 18], [46, 12, 26], [60, 18, 34], [80, 10, 22], [92, 16, 28], [110, 12, 20], [124, 18, 32], [144, 16, 24]];
        for (final b in blocks) {
          final x = b[0].toDouble(), w = b[1].toDouble(), h = b[2].toDouble();
          box(x, 40 - h, w, h, fill(0xFF94A3B8, 0.75));
          for (var r = 0; r < h ~/ 6; r++) {
            for (var k = 0; k < w ~/ 5; k++) {
              box(x + 1.5 + k * 5, 40 - h + 2 + r * 6, 2, 2.5, fill(0xFFFEF9C3, 0.8));
            }
          }
        }
        box(0, 40, 160, 3, fill(0xFF64748B, 0.6));
      case 'forest':
        const trees = [4, 16, 27, 40, 52, 66, 79, 92, 104, 117, 129, 142, 154];
        for (var i = 0; i < trees.length; i++) {
          final x = trees[i].toDouble();
          poly([x - 7, 42.0 - (i % 3) * 3, x, 18.0 - (i % 3) * 4, x + 7, 42.0 - (i % 3) * 3], fill(i.isOdd ? 0xFF2F6B2A : 0xFF3F7D32));
          box(x - 1, 41.0 - (i % 3) * 3, 2, 4, fill(0xFF5B3A1E));
        }
      case 'cave':
        box(0, 0, 160, 12, fill(0xFF3F372F));
        for (var i = 0; i < 16; i++) {
          poly([i * 10.0, 12, i * 10.0 + 5, 18.0 + (i % 3) * 5, i * 10.0 + 10, 12], fill(0xFF3F372F));
        }
        for (final r in const [[20, 60, 6], [70, 64, 4], [140, 58, 7]]) {
          oval(r[0].toDouble(), r[1].toDouble(), r[2] * 1.6, r[2].toDouble(), fill(0xFF6B5F52, 0.7));
        }
      case 'water':
        box(0, 38, 160, 62, fill(0xFF3B8FD4, 0.55));
        final wave = Paint()
          ..color = Colors.white.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6 * sx;
        for (var r = 0; r < 9; r++) {
          for (var k = 0; k < 8; k++) {
            final x = k * 20.0 + (r % 2) * 10, y = 42 + r * 6.5;
            canvas.drawPath(
                Path()
                  ..moveTo(x * sx, y * sy)
                  ..quadraticBezierTo((x + 3) * sx, (y - 2) * sy, (x + 6) * sx, y * sy)
                  ..quadraticBezierTo((x + 9) * sx, (y + 2) * sy, (x + 12) * sx, y * sy),
                wave);
          }
        }
      case 'mountain' || 'volcano':
        final volcano = scene == 'volcano';
        poly([-10, 42, 30, 8, 70, 42], fill(volcano ? 0xFF7C2D12 : 0xFF8F8A80, 0.8));
        poly([50, 42, 100, 2, 150, 42], fill(volcano ? 0xFF9A3412 : 0xFFA8A29E, 0.85));
        poly([120, 42, 150, 16, 180, 42], fill(volcano ? 0xFF7C2D12 : 0xFF8F8A80, 0.8));
        if (volcano) {
          poly([92, 8, 100, 2, 108, 8], fill(0xFFF97316));
          for (final r in const [[100, -4, 6], [106, -10, 5], [96, -14, 4]]) {
            canvas.drawCircle(Offset(r[0] * sx, (r[1] + 4) * sy), r[2] * sx, fill(0xFF57534E, 0.5));
          }
        } else {
          poly([22, 15, 30, 8, 38, 15], fill(0xFFFFFFFF));
          poly([90, 10, 100, 2, 110, 10], fill(0xFFFFFFFF));
        }
      case 'snow':
        oval(30, 42, 45, 12, fill(0xFFFFFFFF, 0.9));
        oval(120, 40, 55, 14, fill(0xFFFFFFFF, 0.9));
        for (var i = 0; i < 30; i++) {
          canvas.drawCircle(Offset(((i * 37) % 160) * sx, ((i * 23) % 40) * sy), 0.8 * sx, fill(0xFFFFFFFF));
        }
      case 'tower':
        for (final x in const [10, 40, 120, 150]) {
          box(x - 4.0, 6, 8, 38, fill(0xFF5B4B8A, 0.8));
          box(x - 6.0, 4, 12, 3, fill(0xFF4C3D7A));
        }
        for (final g in const [[60, 40], [80, 42], [100, 40]]) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH((g[0] - 3) * sx, (g[1] - 7) * sy, 6 * sx, 8 * sy), Radius.circular(3 * sx)), fill(0xFF6D5BA3, 0.7));
        }
      case 'sky':
        for (final cl in const [[20, 14, 12], [70, 8, 16], [130, 18, 13], [100, 30, 9]]) {
          final x = cl[0].toDouble(), y = cl[1].toDouble(), r = cl[2].toDouble();
          oval(x, y, r, r * 0.45, fill(0xFFFFFFFF, 0.9));
          oval(x + r * 0.6, y - 2, r * 0.6, r * 0.4, fill(0xFFFFFFFF, 0.9));
        }
      case 'center':
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(64 * sx, 8 * sy, 32 * sx, 30 * sy), Radius.circular(3 * sx)), fill(0xFFFFFFFF, 0.8));
        box(77, 13, 6, 18, fill(0xFFEF4444));
        box(71, 19, 18, 6, fill(0xFFEF4444));
    }
    for (var i = 0; i < 50; i++) {
      box(0, i * 2.0, 160, 0.4, fill(0xFFFFFFFF, 0.2));
    }
    final (foe, mine) = _platforms[bw]!;
    for (final p in [foe, mine]) {
      oval(p[0], p[1], p[2], p[3], Paint()..color = c[2]);
      oval(p[0], p[1] - p[3] * 0.15, p[2] * 0.91, p[3] * 0.75, Paint()..color = c[3]);
    }
  }

  @override
  bool shouldRepaint(BattleScenePainter old) => old.scene != scene || old.weather != weather || old.bw != bw;
}

/// O cenário continuando além da borda da tela: cópias espelhadas em volta (emendam sem corte). Quando a câmera do
/// golpe treme, gira ou se afasta, aparece mais cenário em vez da borda. Igual ao site.
class SceneBleed extends StatelessWidget {
  const SceneBleed({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Stack(clipBehavior: Clip.none, children: [
          for (final j in const [-1, 0, 1])
            for (final i in const [-1, 0, 1])
              Positioned(
                left: i * w,
                top: j * h,
                width: w,
                height: h,
                child: i == 0 && j == 0 ? child : Transform.flip(flipX: i != 0, flipY: j != 0, child: child),
              ),
        ]);
      });
}

/// As estrelas da noite no céu do cenário (paradas: uma animação sem fim prenderia as telas que esperam tudo parar).
class _NightStars extends StatelessWidget {
  const _NightStars({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(painter: _StarsPainter(), size: Size.infinite);
}

class _StarsPainter extends CustomPainter {
  const _StarsPainter();
  static const _stars = [
    (0.08, 0.20, 1.5), (0.22, 0.08, 1.0), (0.37, 0.30, 1.5), (0.51, 0.12, 1.0), (0.66, 0.24, 2.0), (0.78, 0.06, 1.0), (0.90, 0.18, 1.5), (0.15, 0.38, 1.0), (0.72, 0.40, 1.0),
    (0.03, 0.06, 1.5), (0.30, 0.18, 1.0), (0.44, 0.05, 2.0), (0.58, 0.33, 1.0), (0.84, 0.32, 1.5), (0.96, 0.04, 1.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFFFFFFFF);
    final k = size.width / 256;
    for (final (x, y, r) in _stars) {
      canvas.drawCircle(Offset(size.width * x, size.height * y / 0.45), r * k, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// O cenário vivo do mapa (por cima do fundo, atrás de tudo): nuvens andando no céu de dia, folhas caindo na floresta e
/// nas flores, o brilho das ondas no mar, fumaça nas cidades industriais e no vulcão, neve fininha na neve e vagalumes
/// à noite no mato. Igual ao site (MapAmbience).
class MapAmbience extends StatefulWidget {
  const MapAmbience({super.key, required this.scene, this.hour, this.season});
  final String scene;
  final int? hour;

  /// A estação (spring, summer, autumn, winter): flores, folhas laranja ou neve nos lugares abertos.
  final String? season;

  /// Os lugares a céu aberto que mudam com a estação. Igual ao site.
  static const seasonScenes = ['grass', 'forest', 'flowers', 'bamboo', 'park', 'lakeside', 'lake', 'mountain', 'swamp', 'city', 'ruins', 'wildarea', 'bridge', 'town-village', 'town-forest', 'town-flower', 'town-city', 'town-water', 'town-port'];

  /// O que se mexe em cada cenário (sem nada nos lugares fechados).
  static List<String> kindsOf(String scene, int hour, [String? season]) {
    final night = hour >= 19 || hour < 6;
    final open = BattleBackdrop._nightScenes.contains(scene);
    return [
      // A estação (como no Black & White): flores na primavera, folhas laranja no outono, neve no inverno.
      if (season != null && season != 'summer' && seasonScenes.contains(scene)) season,
      if (open && !night && !const ['underwater'].contains(scene)) 'clouds',
      if (const ['forest', 'flowers', 'bamboo', 'town-forest', 'town-flower', 'park'].contains(scene)) 'leaves',
      if (const ['water', 'beach', 'lake', 'lakeside', 'town-port', 'town-island', 'town-water'].contains(scene)) 'waves',
      if (const ['town-industrial', 'volcano', 'town-volcano'].contains(scene)) 'smoke',
      if (const ['snow', 'town-snow', 'acuity'].contains(scene)) 'snow',
      if (night && const ['grass', 'forest', 'flowers', 'swamp', 'lakeside', 'town-village', 'town-forest', 'park'].contains(scene)) 'fireflies',
      // O ginásio (e a sala da Elite) do tipo: brasas no de fogo, faíscas no elétrico, bolhas no de água... Igual ao site.
      if (gymKind(scene) case final k?) k,
    ];
  }

  /// O que se mexe no ginásio de cada tipo. Igual ao site (GYM_AMBIENCE).
  static const gymKinds = {'fire': 'embers', 'electric': 'sparks', 'water': 'bubbles', 'ice': 'snow', 'grass': 'leaves', 'ghost': 'wisps'};

  /// O efeito do ginásio (ou da sala da Elite) desse cenário, se tiver.
  static String? gymKind(String scene) {
    final m = RegExp(r'^(gym|elite)-(\w+)$').firstMatch(scene);
    return m == null ? null : gymKinds[m.group(2)];
  }

  @override
  State<MapAmbience> createState() => _MapAmbienceState();
}

class _MapAmbienceState extends State<MapAmbience> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kinds = MapAmbience.kindsOf(widget.scene, widget.hour ?? DateTime.now().hour, widget.season);
    if (kinds.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(key: ValueKey('ambience-${kinds.join('-')}'), painter: _AmbiencePainter(kinds, _c.value), size: Size.infinite),
      ),
    );
  }
}

class _AmbiencePainter extends CustomPainter {
  _AmbiencePainter(this.kinds, this.t);
  final List<String> kinds;
  final double t;

  // Um número de 0 a 1 que sempre dá o mesmo para i.
  static double _r(int i) {
    final x = sin(i * 127.1 + 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    for (final kind in kinds) {
      switch (kind) {
        case 'clouds':
          final p = Paint()..color = const Color(0x40FFFFFF);
          for (var i = 0; i < 3; i++) {
            final x = ((t * (0.6 + i * 0.25) + _r(i)) % 1.3 - 0.15) * w;
            final y = h * (0.05 + 0.08 * i);
            canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: w * 0.22, height: h * 0.05), p);
            canvas.drawOval(Rect.fromCenter(center: Offset(x + w * 0.05, y - h * 0.02), width: w * 0.12, height: h * 0.05), p);
          }
        case 'leaves':
          for (var i = 0; i < 9; i++) {
            final k = (t * 3 + _r(i)) % 1;
            final x = (_r(i + 20) + k * 0.3 + sin((k + i) * 6) * 0.03) % 1 * w;
            final y = k * h * 1.1 - h * 0.05;
            final p = Paint()..color = (i.isEven ? const Color(0xCC7CB342) : const Color(0xCCE0A030));
            canvas.save();
            canvas.translate(x, y);
            canvas.rotate(k * 12 + i);
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.012, height: w * 0.006), p);
            canvas.restore();
          }
        case 'waves':
          for (var i = 0; i < 10; i++) {
            final k = (t * 4 + _r(i)) % 1;
            final a = sin(k * pi);
            final p = Paint()
              ..color = Color.fromRGBO(255, 255, 255, 0.55 * a)
              ..strokeWidth = h * 0.004;
            final x = _r(i + 40) * w, y = h * (0.42 + 0.25 * _r(i + 60));
            canvas.drawLine(Offset(x, y), Offset(x + w * 0.04, y), p);
          }
        case 'smoke':
          for (var i = 0; i < 6; i++) {
            final k = (t * 2 + _r(i)) % 1;
            final p = Paint()..color = Color.fromRGBO(120, 120, 130, 0.35 * (1 - k));
            final x = (0.15 + 0.7 * _r(i + 80)) * w + sin(k * 4 + i) * w * 0.02;
            final y = h * (0.45 - 0.4 * k);
            canvas.drawCircle(Offset(x, y), w * (0.012 + 0.03 * k), p);
          }
        case 'snow':
          final p = Paint()..color = const Color(0xCCFFFFFF);
          for (var i = 0; i < 24; i++) {
            final k = (t * 2 + _r(i)) % 1;
            final x = (_r(i + 100) + sin(k * 6 + i) * 0.02) % 1 * w;
            canvas.drawCircle(Offset(x, k * h), w * 0.0035, p);
          }
        case 'spring':
          // Florzinhas no chão balançando e pétalas rosa caindo.
          const petals = [Color(0xFFF9A8D4), Color(0xFFFDE047), Color(0xFFFFFFFF), Color(0xFFC4B5FD)];
          for (var i = 0; i < 14; i++) {
            final x = _r(i + 300) * w, y = h * (0.72 + 0.26 * _r(i + 320));
            final sway = sin(t * 30 + i) * w * 0.002;
            final p = Paint()..color = petals[i % 4];
            for (var k = 0; k < 4; k++) {
              canvas.drawCircle(Offset(x + sway + cos(k * pi / 2) * w * 0.004, y + sin(k * pi / 2) * w * 0.004), w * 0.0035, p);
            }
            canvas.drawCircle(Offset(x + sway, y), w * 0.0025, Paint()..color = const Color(0xFFF59E0B));
          }
          for (var i = 0; i < 12; i++) {
            final k = (t * 2.5 + _r(i + 340)) % 1;
            canvas.save();
            canvas.translate((_r(i + 360) + k * 0.25 + sin((k + i) * 7) * 0.03) % 1 * w, k * h * 1.1 - h * 0.05);
            canvas.rotate(k * 10 + i);
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.009, height: w * 0.005), Paint()..color = const Color(0xD9F9A8D4));
            canvas.restore();
          }
        case 'autumn':
          // Tudo um pouco alaranjado e folhas laranja e vermelhas caindo.
          canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x21EA7828));
          const leaves = [Color(0xE6EA580C), Color(0xD9DC2626), Color(0xE6F59E0B)];
          for (var i = 0; i < 14; i++) {
            final k = (t * 2.2 + _r(i + 400)) % 1;
            canvas.save();
            canvas.translate((_r(i + 420) + k * 0.35 + sin((k + i) * 6) * 0.04) % 1 * w, k * h * 1.1 - h * 0.05);
            canvas.rotate(k * 12 + i);
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.014, height: w * 0.007), Paint()..color = leaves[i % 3]);
            canvas.restore();
          }
        case 'winter':
          // Tudo mais frio (azulado), geada no chão e neve fina caindo.
          canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x29C8E1FF));
          final frost = Rect.fromLTWH(0, h * 0.7, w, h * 0.3);
          canvas.drawRect(frost, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00FFFFFF), Color(0x59FFFFFF)]).createShader(frost));
          final flake = Paint()..color = const Color(0xD9FFFFFF);
          for (var i = 0; i < 30; i++) {
            final k = (t * 1.6 + _r(i + 500)) % 1;
            canvas.drawCircle(Offset((_r(i + 520) + sin(k * 6 + i) * 0.02 + 1) % 1 * w, k * h), w * (0.0025 + 0.002 * _r(i + 540)), flake);
          }
        case 'embers':
          // Brasas subindo do chão, cada vez mais vermelhas e apagando.
          for (var i = 0; i < 14; i++) {
            final k = (t * 3 + _r(i + 600)) % 1;
            final o = Offset((_r(i + 620) + sin(k * 5 + i) * 0.02) * w, h * (0.95 - 0.8 * k));
            canvas.drawCircle(o, w * 0.01 * (1 - k * 0.5), Paint()..color = Color.fromRGBO(255, 120, 40, 0.22 * (1 - k)));
            canvas.drawCircle(o, w * 0.004 * (1 - k * 0.5), Paint()..color = Color.fromRGBO(255, (200 - 140 * k).round(), 60, 0.9 * (1 - k)));
          }
        case 'sparks':
          // Faíscas piscando e, de vez em quando, um raio com o clarão.
          for (var i = 0; i < 8; i++) {
            final a = sin(t * 90 + i * 1.7);
            if (a < 0.6) continue;
            final x = _r(i + 700) * w, y = h * (0.3 + 0.5 * _r(i + 720)), d = w * 0.012;
            canvas.drawPath(
                Path()
                  ..moveTo(x - d, y - d)
                  ..lineTo(x, y - d * 0.2)
                  ..lineTo(x - d * 0.3, y + d * 0.2)
                  ..lineTo(x + d, y + d),
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = max(1.0, w * 0.003)
                  ..color = Color.fromRGBO(253, 224, 71, (a - 0.6) / 0.4));
          }
          if ((t * 6) % 1 < 0.04) {
            canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x24FFFFD2));
            final bx = _r((t * 6).floor() + 740) * w;
            final bolt = Path()..moveTo(bx, 0);
            for (var s = 1; s <= 5; s++) {
              bolt.lineTo(bx + (s.isOdd ? 1 : -1) * w * 0.025, h * 0.12 * s);
            }
            canvas.drawPath(bolt, Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = max(2.0, w * 0.005)
              ..color = const Color(0xE6FFFFDC));
          }
        case 'bubbles':
          // Bolhas subindo e balançando.
          for (var i = 0; i < 14; i++) {
            final k = (t * 2.5 + _r(i + 800)) % 1;
            canvas.drawCircle(Offset((_r(i + 820) + sin(k * 8 + i) * 0.015) * w, h * (1 - k)), w * (0.004 + 0.004 * _r(i + 840)), Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = max(1.0, w * 0.0015)
              ..color = Color.fromRGBO(255, 255, 255, 0.6 * (1 - k * 0.5)));
          }
        case 'wisps':
          // Chamas-fantasma roxas flutuando e sumindo.
          for (var i = 0; i < 6; i++) {
            final k = (t * 1.5 + _r(i + 900)) % 1;
            final a = sin(k * pi);
            final o = Offset((_r(i + 920) + sin(k * 3 + i) * 0.05) * w, h * (0.8 - 0.5 * k));
            canvas.drawCircle(o, w * 0.012, Paint()..color = Color.fromRGBO(167, 139, 250, 0.35 * a));
            canvas.drawCircle(o, w * 0.005, Paint()..color = Color.fromRGBO(237, 233, 254, 0.8 * a));
          }
        case 'fireflies':
          for (var i = 0; i < 10; i++) {
            final a = 0.5 + 0.5 * sin(t * 40 + i * 2);
            final x = (_r(i + 200) + sin(t * 6 + i) * 0.04) * w;
            final y = h * (0.45 + 0.4 * _r(i + 220) + cos(t * 5 + i) * 0.03);
            canvas.drawCircle(Offset(x, y), w * 0.008, Paint()..color = Color.fromRGBO(255, 240, 120, 0.25 * a));
            canvas.drawCircle(Offset(x, y), w * 0.003, Paint()..color = Color.fromRGBO(255, 250, 180, 0.9 * a));
          }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AmbiencePainter old) => old.t != t;
}

/// Os NPCs parados pela cidade, pequenos lá no fundo, como nos jogos (só nas cidades). Igual ao site (TownWalkers).
class TownWalkers extends StatelessWidget {
  const TownWalkers({super.key, required this.scene});
  final String scene;

  /// Quem está pelas cidades (treinadores comuns).
  static const walkers = ['lass', 'gentleman', 'youngster', 'hiker', 'beauty', 'lady'];

  /// Onde cada um fica em cada cidade (x de 0 a 1 e o pé, fração da altura, lá no fundo): no chão firme,
  /// fora da água, da lagoa, da rua e dos trilhos. Quem está à esquerda olha para o meio. Igual ao site (WALK_SPOTS_OF).
  static const spotsOf = <String, List<(double, double)>>{
    'town-village': [(0.18, 0.48), (0.44, 0.47), (0.62, 0.49), (0.86, 0.48)],
    'town-port': [(0.28, 0.5), (0.52, 0.49), (0.74, 0.5)],
    'town-metro': [(0.12, 0.47), (0.27, 0.46), (0.72, 0.46), (0.88, 0.47)],
    'town-snow': [(0.2, 0.47), (0.44, 0.46), (0.58, 0.47), (0.79, 0.47)],
    'town-mountain': [(0.14, 0.47), (0.36, 0.47), (0.62, 0.47), (0.86, 0.48)],
    'town-island': [(0.2, 0.48), (0.4, 0.47), (0.6, 0.47), (0.82, 0.48)],
    'town-old': [(0.3, 0.47), (0.44, 0.46), (0.7, 0.47)],
    'town-forest': [(0.25, 0.48), (0.5, 0.46), (0.75, 0.48)],
    'town-flower': [(0.2, 0.46), (0.42, 0.46), (0.58, 0.46), (0.8, 0.46)],
    'town-desert': [(0.14, 0.47), (0.3, 0.48), (0.7, 0.48), (0.86, 0.47)],
    'town-industrial': [(0.12, 0.47), (0.3, 0.46), (0.68, 0.46), (0.88, 0.47)],
    'town-water': [],
    'town-volcano': [(0.18, 0.48), (0.82, 0.48)],
    'town-league': [(0.25, 0.5), (0.36, 0.47), (0.64, 0.47), (0.75, 0.5)],
  };
  static const spots = [(0.2, 0.47), (0.4, 0.47), (0.6, 0.47), (0.8, 0.47)];

  /// O tamanho de cada um (fração da altura): pequenos, longe.
  static const size = 0.09;

  /// Quem fica em cada lugar nesta cidade (nada fora das cidades). Igual ao site (townWalkers).
  static List<({String id, double x, double foot, bool left})> of(String scene) {
    if (!scene.startsWith('town-')) return const [];
    final seed = scene.codeUnits.fold<int>(0, (a, c) => a + c);
    return [
      for (final (i, (x, foot)) in (spotsOf[scene] ?? spots).indexed) (id: walkers[(seed + i * 5) % walkers.length], x: x, foot: foot, left: x < 0.5),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final list = of(scene);
    if (list.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        final h = box.maxHeight * size;
        return Stack(key: const ValueKey('town-walkers'), clipBehavior: Clip.hardEdge, children: [
          for (final w in list)
            Positioned(
              left: box.maxWidth * w.x - h / 2,
              top: box.maxHeight * (w.foot - size),
              width: h,
              height: h,
              child: Transform.flip(
                flipX: w.left,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    maxWidth: double.infinity,
                    child: Image.asset('assets/database/sprites/trainers/${w.id}.png', height: h, fit: BoxFit.fitHeight, filterQuality: FilterQuality.none),
                  ),
                ),
              ),
            ),
        ]);
      }),
    );
  }
}

/// A passagem de um andar para o outro: uma faixa escura atravessa a tela (como a troca de tela dos jogos). Igual ao site.
class FloorWipe extends StatefulWidget {
  const FloorWipe({super.key});

  @override
  State<FloorWipe> createState() => _FloorWipeState();
}

class _FloorWipeState extends State<FloorWipe> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 480))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            if (_c.isCompleted) return const SizedBox.shrink();
            final k = Curves.easeInOut.transform(_c.value);
            return FractionalTranslation(
              translation: Offset(-1.2 + 2.4 * k, 0),
              child: const DecoratedBox(
                key: ValueKey('floor-wipe'),
                decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x000B1020), Color(0xE60B1020), Color(0xE60B1020), Color(0x000B1020)], stops: [0, 0.3, 0.7, 1])),
                child: SizedBox.expand(),
              ),
            );
          },
        ),
      );
}
