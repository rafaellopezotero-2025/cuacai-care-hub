export interface PuntoEvolucionHistorica {
  mes: string;
  etiqueta: string;
  valor: number;
}

const MESES_CORTOS = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"];

function etiquetaMes(mes: string): string {
  const [anio = "", m = ""] = mes.split("-");
  const idx = Number(m) - 1;
  return `${MESES_CORTOS[idx] ?? m} ${anio.slice(2)}`;
}

/** Completa con cero los meses intermedios para no cortar la línea temporal. */
export function completarMeses(
  evolucion: { mes: string; valor: number }[],
): PuntoEvolucionHistorica[] {
  if (evolucion.length === 0) return [];
  const ordenado = [...evolucion].sort((a, b) => a.mes.localeCompare(b.mes));
  const mapa = new Map(ordenado.map((e) => [e.mes, e.valor]));
  const [anioMin = 0, mesMin = 1] = (ordenado[0]?.mes ?? "").split("-").map(Number);
  const [anioMax = 0, mesMax = 1] = (ordenado[ordenado.length - 1]?.mes ?? "").split("-").map(Number);
  const resultado: PuntoEvolucionHistorica[] = [];
  let anio = anioMin;
  let mes = mesMin;
  while (anio < anioMax || (anio === anioMax && mes <= mesMax)) {
    const clave = `${anio}-${String(mes).padStart(2, "0")}`;
    resultado.push({ mes: clave, etiqueta: etiquetaMes(clave), valor: mapa.get(clave) ?? 0 });
    mes += 1;
    if (mes > 12) {
      mes = 1;
      anio += 1;
    }
  }
  return resultado;
}
