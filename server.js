// Backend: Express + MySQL
// Instalar:  npm init -y && npm i express mysql2 cors
// Ejecutar:  node server.js   (puerto 4000)

const express = require("express");
const cors = require("cors");
const mysql = require("mysql2/promise");

const app = express();
app.use(cors());
app.use(express.json());

const pool = mysql.createPool({
  host: "localhost",
  user: "root",
  password: "",            // <-- tu contraseña de MySQL
  database: "farmacia_db",
  waitForConnections: true,
  connectionLimit: 10,
});

// 1) Medicamentos con las sedes donde hay disponibilidad
app.get("/api/medicamentos", async (req, res) => {
  try {
    const [rows] = await pool.query(
      "SELECT * FROM vista_disponibilidad ORDER BY nombre, sede"
    );
    const mapa = new Map();
    for (const r of rows) {
      if (!mapa.has(r.id_medicamento)) {
        mapa.set(r.id_medicamento, {
          id_medicamento: r.id_medicamento,
          nombre: r.nombre,
          principio_activo: r.principio_activo,
          concentracion: r.concentracion,
          forma: r.forma,
          requiere_formula: !!r.requiere_formula,
          sedes: [],
        });
      }
      mapa.get(r.id_medicamento).sedes.push({
        id_sede: r.id_sede,
        sede: r.sede,
        direccion: r.direccion_sede,
        ciudad: r.ciudad,
        cantidad: r.cantidad,
      });
    }
    res.json([...mapa.values()]);
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

// 2) Fórmulas y dosificación de un paciente
app.get("/api/pacientes/:id/formulas", async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT f.id_formula, f.fecha_emision, f.estado, c.nombre AS medico,
              m.nombre AS medicamento, m.concentracion,
              d.dosis, d.frecuencia_horas, d.duracion_dias, d.cantidad_total
       FROM formula f
       JOIN cuenta c ON c.id_cuenta = f.id_medico
       JOIN formula_detalle d ON d.id_formula = f.id_formula
       JOIN medicamento m ON m.id_medicamento = d.id_medicamento
       WHERE f.id_paciente = ?
       ORDER BY f.fecha_emision DESC`,
      [req.params.id]
    );
    const mapa = new Map();
    for (const r of rows) {
      if (!mapa.has(r.id_formula)) {
        mapa.set(r.id_formula, {
          id_formula: r.id_formula,
          fecha_emision: r.fecha_emision,
          estado: r.estado,
          medico: r.medico,
          medicamentos: [],
        });
      }
      mapa.get(r.id_formula).medicamentos.push({
        medicamento: r.medicamento,
        concentracion: r.concentracion,
        dosis: r.dosis,
        frecuencia_horas: r.frecuencia_horas,
        duracion_dias: r.duracion_dias,
        cantidad_total: r.cantidad_total,
      });
    }
    res.json([...mapa.values()]);
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

// 3) Programar la recogida de una fórmula en una sede
app.post("/api/reclamaciones", async (req, res) => {
  const { id_formula, id_sede, fecha_programada } = req.body;
  const conn = await pool.getConnection();
  try {
    // Verifica que la sede tenga stock de todos los medicamentos de la fórmula
    const [faltantes] = await conn.query(
      `SELECT m.nombre
       FROM formula_detalle d
       JOIN medicamento m ON m.id_medicamento = d.id_medicamento
       LEFT JOIN inventario i
         ON i.id_medicamento = d.id_medicamento AND i.id_sede = ?
       WHERE d.id_formula = ? AND COALESCE(i.cantidad, 0) < d.cantidad_total`,
      [id_sede, id_formula]
    );
    if (faltantes.length) {
      return res.status(409).json({
        error: "Sin disponibilidad suficiente en esta sede",
        medicamentos: faltantes.map((f) => f.nombre),
      });
    }
    const [r] = await conn.query(
      "INSERT INTO reclamacion (id_formula, id_sede, fecha_programada) VALUES (?, ?, ?)",
      [id_formula, id_sede, fecha_programada]
    );
    res.status(201).json({ id_reclamacion: r.insertId });
  } catch (e) {
    res.status(500).json({ error: e.message });
  } finally {
    conn.release();
  }
});

app.listen(4000, () => console.log("API lista en http://localhost:4000"));
