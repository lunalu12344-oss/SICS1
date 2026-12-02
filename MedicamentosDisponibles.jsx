import { useEffect, useState } from "react";

const API = "http://localhost:4000/api";

export default function MedicamentosDisponibles() {
  const [medicamentos, setMedicamentos] = useState([]);
  const [busqueda, setBusqueda] = useState("");
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState(null);

  useEffect(() => {
    fetch(`${API}/medicamentos`)
      .then((r) => {
        if (!r.ok) throw new Error("Error al cargar los medicamentos");
        return r.json();
      })
      .then(setMedicamentos)
      .catch((e) => setError(e.message))
      .finally(() => setCargando(false));
  }, []);

  const filtrados = medicamentos.filter((m) =>
    `${m.nombre} ${m.principio_activo}`
      .toLowerCase()
      .includes(busqueda.toLowerCase())
  );

  if (cargando) return <p>Cargando...</p>;
  if (error) return <p>{error}</p>;

  return (
    <div style={{ maxWidth: 800, margin: "0 auto", padding: 16 }}>
      <h1>Medicamentos disponibles</h1>
      <input
        placeholder="Buscar medicamento..."
        value={busqueda}
        onChange={(e) => setBusqueda(e.target.value)}
        style={{ width: "100%", padding: 8, marginBottom: 16 }}
      />
      {filtrados.map((m) => (
        <div
          key={m.id_medicamento}
          style={{ border: "1px solid #ccc", borderRadius: 8, padding: 12, marginBottom: 12 }}
        >
          <h3 style={{ margin: 0 }}>
            {m.nombre} <small>({m.concentracion} · {m.forma})</small>
          </h3>
          <p style={{ margin: "4px 0" }}>
            {m.principio_activo} · {m.requiere_formula ? "Requiere fórmula" : "Venta libre"}
          </p>
          <strong>Disponible en:</strong>
          <ul>
            {m.sedes.map((s) => (
              <li key={s.id_sede}>
                {s.sede} ({s.ciudad}) – {s.direccion} – {s.cantidad} unidades
              </li>
            ))}
          </ul>
        </div>
      ))}
    </div>
  );
}
