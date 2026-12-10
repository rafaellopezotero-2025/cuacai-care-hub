CREATE OR REPLACE FUNCTION public.dashboard_resumen(
  p_desde date DEFAULT NULL, p_hasta date DEFAULT NULL, p_estado_id uuid DEFAULT NULL,
  p_tipo_tx_id uuid DEFAULT NULL, p_cobertura_id uuid DEFAULT NULL, p_centro_id uuid DEFAULT NULL,
  p_localidad text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path = public AS $$
DECLARE v jsonb; v_filtrado boolean;
BEGIN
  IF NOT public.has_permission(auth.uid(), 'dashboard.ver') THEN
    RAISE EXCEPTION 'No autorizado' USING ERRCODE = '42501';
  END IF;

  -- El padrón y las distribuciones históricas no se reducen por el período.
  v_filtrado := p_estado_id IS NOT NULL OR p_tipo_tx_id IS NOT NULL
                OR p_cobertura_id IS NOT NULL OR p_centro_id IS NOT NULL;
  WITH tx_base AS (
    SELECT t.*, p.localidad FROM public.trasplantes t JOIN public.pacientes p ON p.id = t.paciente_id
    WHERE t.activo AND p.activo
      AND (p_estado_id IS NULL OR t.estado_tx_id = p_estado_id) AND (p_tipo_tx_id IS NULL OR t.tipo_tx_id = p_tipo_tx_id)
      AND (p_cobertura_id IS NULL OR t.cobertura_id = p_cobertura_id) AND (p_centro_id IS NULL OR t.centro_tx_id = p_centro_id)
      AND (p_localidad IS NULL OR p.localidad = p_localidad)
  ),
  tx AS (
    SELECT * FROM tx_base
    WHERE (p_desde IS NULL OR fecha_tx >= p_desde) AND (p_hasta IS NULL OR fecha_tx <= p_hasta)
  ),
  pac AS (
    SELECT p.id, p.localidad FROM public.pacientes p WHERE p.activo
      AND (p_localidad IS NULL OR p.localidad = p_localidad)
      AND (NOT v_filtrado OR EXISTS (SELECT 1 FROM tx_base WHERE tx_base.paciente_id = p.id))
  ),
  actual AS (
    SELECT DISTINCT ON (t.paciente_id) t.paciente_id, t.estado_tx_id, t.cobertura_id, t.via_admin_id
    FROM public.trasplantes t JOIN pac ON pac.id = t.paciente_id
    WHERE t.activo AND (NOT v_filtrado OR t.id IN (SELECT id FROM tx_base))
    ORDER BY t.paciente_id, t.fecha_tx DESC NULLS LAST, t.created_at DESC
  ),
  por_estado AS (
    SELECT e.id, e.estado_tx AS nombre, e.codigo, count(a.paciente_id) AS valor
    FROM public.estados_tx e LEFT JOIN actual a ON a.estado_tx_id = e.id WHERE e.activo GROUP BY e.id, e.estado_tx, e.codigo, e.orden ORDER BY e.orden
  )
  SELECT jsonb_build_object(
    'kpis', jsonb_build_object(
      'total_pacientes', (SELECT count(*) FROM pac),
      'total_trasplantes', (SELECT count(*) FROM tx),
      'trasplantes_sin_fecha', (SELECT count(*) FROM tx_base WHERE fecha_tx IS NULL),
      'por_estado', (SELECT coalesce(jsonb_object_agg(codigo, valor), '{}'::jsonb) FROM por_estado)
    ),
    'por_estado', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', id, 'nombre', nombre, 'codigo', codigo, 'valor', valor)), '[]'::jsonb) FROM por_estado WHERE valor > 0),
    'por_tipo', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', ti.id, 'nombre', coalesce(ti.tipo_tx, 'Sin tipo'), 'valor', s.c) ORDER BY s.c DESC), '[]'::jsonb)
                 FROM (SELECT tipo_tx_id, count(*) c FROM tx_base GROUP BY 1) s LEFT JOIN public.tipos_tx ti ON ti.id = s.tipo_tx_id),
    'por_cobertura', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', co.id, 'nombre', coalesce(co.descripcion, 'Sin cobertura'), 'valor', s.c) ORDER BY s.c DESC), '[]'::jsonb)
                 FROM (SELECT cobertura_id, count(*) c FROM actual GROUP BY 1) s LEFT JOIN public.coberturas co ON co.id = s.cobertura_id),
    'por_via', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', vi.id, 'nombre', coalesce(vi.descripcion, 'Sin vía'), 'valor', s.c) ORDER BY s.c DESC), '[]'::jsonb)
                 FROM (SELECT via_admin_id, count(*) c FROM actual GROUP BY 1) s LEFT JOIN public.vias_admin vi ON vi.id = s.via_admin_id),
    'por_centro', (SELECT coalesce(jsonb_agg(jsonb_build_object('id', ce.id, 'nombre', coalesce(ce.nombre, 'Sin centro'), 'valor', s.c) ORDER BY s.c DESC), '[]'::jsonb)
                 FROM (SELECT centro_tx_id, count(*) c FROM tx_base GROUP BY 1) s LEFT JOIN public.centros_tx ce ON ce.id = s.centro_tx_id),
    'por_localidad', (SELECT coalesce(jsonb_agg(jsonb_build_object('nombre', coalesce(localidad, 'Sin localidad'), 'valor', c) ORDER BY c DESC), '[]'::jsonb)
                 FROM (SELECT localidad, count(*) c FROM pac GROUP BY 1) s),
    'evolucion', (SELECT coalesce(jsonb_agg(jsonb_build_object('mes', to_char(m, 'YYYY-MM'), 'valor', c) ORDER BY m), '[]'::jsonb)
                 FROM (SELECT date_trunc('month', fecha_tx) m, count(*) c FROM tx_base WHERE fecha_tx IS NOT NULL GROUP BY 1) s)
  ) INTO v;
  RETURN v;
END $$;
REVOKE EXECUTE ON FUNCTION public.dashboard_resumen(date,date,uuid,uuid,uuid,uuid,text) FROM public, anon;