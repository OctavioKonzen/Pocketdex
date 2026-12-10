// Os detalhes do mapa do Pokélike: a placa do lugar ao chegar e as pegadas do caminho. Igual ao app (MapFx em factory_panels.dart).

/**
 * O nome que desce na placa ao chegar num lugar (null: sem placa neste andar).
 * Dentro de um lugar, no primeiro andar dele; na cidade, ao chegar; na rota, no primeiro andar.
 */
export function placeSign({ inside = null, town = false, pos = 0, dungeonPos = 0, routeLength = 10, to = '', route = '' }) {
  if (inside) return dungeonPos === 0 ? inside : null
  if (town) return pos === routeLength ? to : null
  return pos === 0 ? route : null
}

/** As pegadas do caminho: as já andadas ('done'), a de agora ('now') e as que faltam ('todo'). */
export function footSteps(total, cur) {
  const now = Math.max(0, Math.min(total - 1, cur))
  return Array.from({ length: total }, (_, i) => (i < now ? 'done' : i === now ? 'now' : 'todo'))
}
