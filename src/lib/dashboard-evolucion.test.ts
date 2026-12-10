import { describe, expect, it } from "vitest";
import { completarMeses } from "./dashboard-evolucion";

describe("evolución histórica de trasplantes", () => {
  it("muestra meses de años distintos y completa los meses intermedios con cero", () => {
    const resultado = completarMeses([
      { mes: "2026-02", valor: 2 },
      { mes: "2025-12", valor: 1 },
    ]);

    expect(resultado).toEqual([
      { mes: "2025-12", etiqueta: "dic 25", valor: 1 },
      { mes: "2026-01", etiqueta: "ene 26", valor: 0 },
      { mes: "2026-02", etiqueta: "feb 26", valor: 2 },
    ]);
  });

  it("conserva un único mes histórico aunque no pertenezca al año actual", () => {
    expect(completarMeses([{ mes: "2016-05", valor: 1 }])).toEqual([
      { mes: "2016-05", etiqueta: "may 16", valor: 1 },
    ]);
  });
});
