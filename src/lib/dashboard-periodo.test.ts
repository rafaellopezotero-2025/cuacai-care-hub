import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { completarMeses } from "./dashboard-evolucion";

// La migración vigente contiene la consulta que ejecuta dashboard_resumen.
const sql = readFileSync(
  new URL("../../drizzle/migrations/0009_dashboard_periodo_elegido_datos_incompletos.sql", import.meta.url),
  "utf8",
);

function consultaDe(clave: string, siguiente: string): string {
  const inicio = sql.indexOf(`'${clave}', (SELECT`);
  const fin = sql.indexOf(`'${siguiente}', (SELECT`, inicio + 1);
  if (inicio < 0 || fin < 0) throw new Error(`No se encontró la consulta de ${clave}`);
  return sql.slice(inicio, fin);
}

describe("dashboard: solo el período elegido", () => {
  it("aplica ambos límites de fecha antes de contar los procesos", () => {
    expect(sql).toMatch(/tx AS\s*\(\s*SELECT \* FROM tx_base\s*WHERE \(p_desde IS NULL OR fecha_tx >= p_desde\) AND \(p_hasta IS NULL OR fecha_tx <= p_hasta\)/);
    expect(sql).toContain("'total_trasplantes', (SELECT count(*) FROM tx)");
  });

  it("cuenta trasplantes por tipo desde el período, incluyendo los que no tienen tipo", () => {
    const consulta = consultaDe("por_tipo", "por_cobertura");
    expect(consulta).toContain("FROM tx GROUP BY 1");
    expect(consulta).not.toContain("FROM tx_base");
    expect(consulta).toContain("LEFT JOIN public.tipos_tx");
    expect(consulta).toContain("coalesce(ti.tipo_tx, 'Sin tipo')");
  });

  it("cuenta trasplantes por centro desde el período, incluyendo los que no tienen centro", () => {
    const consulta = consultaDe("por_centro", "por_localidad");
    expect(consulta).toContain("FROM tx GROUP BY 1");
    expect(consulta).not.toContain("FROM tx_base");
    expect(consulta).toContain("LEFT JOIN public.centros_tx");
    expect(consulta).toContain("coalesce(ce.nombre, 'Sin centro')");
  });

  it("agrupa la evolución solo con fechas del período", () => {
    const inicio = sql.indexOf("'evolucion', (SELECT");
    expect(inicio).toBeGreaterThan(-1);
    const consulta = sql.slice(inicio);
    expect(consulta).toContain("FROM tx WHERE fecha_tx IS NOT NULL GROUP BY 1");
    expect(consulta).not.toContain("FROM tx_base");
    expect(completarMeses([{ mes: "2026-09", valor: 1 }])).toEqual([
      { mes: "2026-09", etiqueta: "sep 26", valor: 1 },
    ]);
  });

  it("informa por separado los procesos sin fecha sin asignarles un año", () => {
    expect(sql).toContain("'trasplantes_sin_fecha', (SELECT count(*) FROM tx_base WHERE fecha_tx IS NULL)");
  });
});