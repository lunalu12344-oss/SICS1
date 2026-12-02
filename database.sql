-- =====================================================================
-- Base de datos: farmacia_db  (App web de recogida de medicamentos)
-- Motor: MySQL 8+ / MariaDB 10.5+
-- Actores: usuario (paciente), medico, farmaceutico
-- Normalizacion: 1FN, 2FN y 3FN
-- =====================================================================

DROP DATABASE IF EXISTS farmacia_db;
CREATE DATABASE farmacia_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE farmacia_db;

-- ---------------------------------------------------------------------
-- 1. TABLAS CATALOGO (evitan repetir texto: dependencias transitivas)
-- ---------------------------------------------------------------------
CREATE TABLE rol (
  id_rol TINYINT PRIMARY KEY,
  nombre VARCHAR(20) NOT NULL UNIQUE          -- usuario | medico | farmaceutico
);

CREATE TABLE eps (
  id_eps INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(80) NOT NULL UNIQUE
);

CREATE TABLE ciudad (
  id_ciudad INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE especialidad (
  id_especialidad INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE forma_farmaceutica (
  id_forma INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(40) NOT NULL UNIQUE
);

-- ---------------------------------------------------------------------
-- 2. SEDES
-- ---------------------------------------------------------------------
CREATE TABLE sede (
  id_sede INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(80) NOT NULL,
  direccion VARCHAR(120) NOT NULL,
  id_ciudad INT NOT NULL,
  FOREIGN KEY (id_ciudad) REFERENCES ciudad(id_ciudad)
);

-- ---------------------------------------------------------------------
-- 3. ACTORES
--    cuenta = datos comunes de los 3 actores (login)
--    paciente / medico / farmaceutico = datos propios de cada actor
-- ---------------------------------------------------------------------
CREATE TABLE cuenta (
  id_cuenta INT AUTO_INCREMENT PRIMARY KEY,
  id_rol TINYINT NOT NULL,
  nombre VARCHAR(100) NOT NULL,
  correo VARCHAR(120) NOT NULL UNIQUE,
  contrasena_hash VARCHAR(100) NOT NULL,
  FOREIGN KEY (id_rol) REFERENCES rol(id_rol)
);

CREATE TABLE paciente (                         -- actor: USUARIO
  id_cuenta INT PRIMARY KEY,
  direccion VARCHAR(120) NOT NULL,
  id_eps INT NOT NULL,
  FOREIGN KEY (id_cuenta) REFERENCES cuenta(id_cuenta) ON DELETE CASCADE,
  FOREIGN KEY (id_eps) REFERENCES eps(id_eps)
);

CREATE TABLE medico (                           -- actor: MEDICO
  id_cuenta INT PRIMARY KEY,
  registro_medico VARCHAR(20) NOT NULL UNIQUE,
  id_especialidad INT NOT NULL,
  FOREIGN KEY (id_cuenta) REFERENCES cuenta(id_cuenta) ON DELETE CASCADE,
  FOREIGN KEY (id_especialidad) REFERENCES especialidad(id_especialidad)
);

CREATE TABLE farmaceutico (                     -- actor: FARMACEUTICO
  id_cuenta INT PRIMARY KEY,
  registro_profesional VARCHAR(20) NOT NULL UNIQUE,
  id_sede INT NOT NULL,
  FOREIGN KEY (id_cuenta) REFERENCES cuenta(id_cuenta) ON DELETE CASCADE,
  FOREIGN KEY (id_sede) REFERENCES sede(id_sede)
);

-- ---------------------------------------------------------------------
-- 4. MEDICAMENTOS E INVENTARIO POR SEDE
-- ---------------------------------------------------------------------
CREATE TABLE medicamento (
  id_medicamento INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(80) NOT NULL,
  principio_activo VARCHAR(80) NOT NULL,
  concentracion VARCHAR(40) NOT NULL,
  id_forma INT NOT NULL,
  requiere_formula BOOLEAN NOT NULL DEFAULT TRUE,
  FOREIGN KEY (id_forma) REFERENCES forma_farmaceutica(id_forma)
);

CREATE TABLE inventario (                       -- en que sedes hay cada medicamento
  id_sede INT NOT NULL,
  id_medicamento INT NOT NULL,
  cantidad INT NOT NULL CHECK (cantidad >= 0),
  PRIMARY KEY (id_sede, id_medicamento),
  FOREIGN KEY (id_sede) REFERENCES sede(id_sede),
  FOREIGN KEY (id_medicamento) REFERENCES medicamento(id_medicamento)
);

-- ---------------------------------------------------------------------
-- 5. FORMULAS (el medico las emite) Y DOSIFICACION POR PERSONA
-- ---------------------------------------------------------------------
CREATE TABLE formula (
  id_formula INT AUTO_INCREMENT PRIMARY KEY,
  id_paciente INT NOT NULL,
  id_medico INT NOT NULL,
  fecha_emision DATE NOT NULL,
  estado ENUM('vigente','reclamada','vencida') NOT NULL DEFAULT 'vigente',
  FOREIGN KEY (id_paciente) REFERENCES paciente(id_cuenta),
  FOREIGN KEY (id_medico) REFERENCES medico(id_cuenta)
);

CREATE TABLE formula_detalle (                  -- dosificacion para ESE paciente
  id_formula INT NOT NULL,
  id_medicamento INT NOT NULL,
  dosis VARCHAR(60) NOT NULL,                   -- ej: '1 tableta', '5 ml'
  frecuencia_horas INT NOT NULL,                -- cada cuantas horas
  duracion_dias INT NOT NULL,
  cantidad_total INT NOT NULL,                  -- unidades a entregar
  PRIMARY KEY (id_formula, id_medicamento),
  FOREIGN KEY (id_formula) REFERENCES formula(id_formula) ON DELETE CASCADE,
  FOREIGN KEY (id_medicamento) REFERENCES medicamento(id_medicamento)
);

-- ---------------------------------------------------------------------
-- 6. RECLAMACION (recogida del medicamento en una sede)
-- ---------------------------------------------------------------------
CREATE TABLE reclamacion (
  id_reclamacion INT AUTO_INCREMENT PRIMARY KEY,
  id_formula INT NOT NULL,
  id_sede INT NOT NULL,
  id_farmaceutico INT NULL,                     -- se asigna al entregar
  fecha_programada DATETIME NOT NULL,
  fecha_entrega DATETIME NULL,
  estado ENUM('programada','entregada','cancelada') NOT NULL DEFAULT 'programada',
  FOREIGN KEY (id_formula) REFERENCES formula(id_formula),
  FOREIGN KEY (id_sede) REFERENCES sede(id_sede),
  FOREIGN KEY (id_farmaceutico) REFERENCES farmaceutico(id_cuenta)
);

-- ---------------------------------------------------------------------
-- 7. VISTA PARA REACT: disponibilidad de medicamentos por sede
-- ---------------------------------------------------------------------
CREATE VIEW vista_disponibilidad AS
SELECT m.id_medicamento, m.nombre, m.principio_activo, m.concentracion,
       f.nombre AS forma, m.requiere_formula,
       s.id_sede, s.nombre AS sede, s.direccion AS direccion_sede,
       c.nombre AS ciudad, i.cantidad
FROM inventario i
JOIN medicamento m ON m.id_medicamento = i.id_medicamento
JOIN forma_farmaceutica f ON f.id_forma = m.id_forma
JOIN sede s ON s.id_sede = i.id_sede
JOIN ciudad c ON c.id_ciudad = s.id_ciudad
WHERE i.cantidad > 0;

-- =====================================================================
-- DATOS DE EJEMPLO
-- =====================================================================
INSERT INTO rol VALUES (1,'usuario'),(2,'medico'),(3,'farmaceutico');

INSERT INTO eps (nombre) VALUES
('Sura'),('Sanitas'),('Nueva EPS'),('Compensar'),('Salud Total'),('Famisanar');

INSERT INTO ciudad (nombre) VALUES ('Bogotá'),('Medellín');

INSERT INTO especialidad (nombre) VALUES
('Medicina general'),('Endocrinología'),('Cardiología');

INSERT INTO forma_farmaceutica (nombre) VALUES
('Tableta'),('Cápsula'),('Jarabe/Suspensión'),('Inhalador'),('Inyectable');

INSERT INTO sede (nombre, direccion, id_ciudad) VALUES
('Sede Chapinero','Cra 13 # 60-25',1),
('Sede Suba','Av. Suba # 115-40',1),
('Sede Kennedy','Cll 38 Sur # 78-12',1),
('Sede El Poblado','Cra 43A # 10-50',2);

-- Cuentas: 1-20 usuarios, 21-23 medicos, 24-27 farmaceuticos
-- (contrasena_hash: reemplazar por hashes reales generados con bcrypt)
INSERT INTO cuenta (id_rol, nombre, correo, contrasena_hash) VALUES
(1,'Laura Gómez','laura.gomez@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Carlos Ramírez','carlos.ramirez@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'María Fernanda López','maria.lopez@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Andrés Torres','andres.torres@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Camila Rojas','camila.rojas@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Juan Pablo Martínez','juan.martinez@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Valentina Herrera','valentina.herrera@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Santiago Castro','santiago.castro@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Daniela Moreno','daniela.moreno@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Felipe Vargas','felipe.vargas@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Natalia Peña','natalia.pena@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Sebastián Ortiz','sebastian.ortiz@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Paula Andrea Díaz','paula.diaz@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Miguel Ángel Suárez','miguel.suarez@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Isabella Cárdenas','isabella.cardenas@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Diego Alejandro Ruiz','diego.ruiz@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Sofía Jiménez','sofia.jimenez@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Julián Mejía','julian.mejia@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Mariana Acosta','mariana.acosta@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(1,'Nicolás Pardo','nicolas.pardo@correo.com','$2b$10$HASH_DE_EJEMPLO'),
(2,'Dr. Ricardo Salazar','ricardo.salazar@clinica.com','$2b$10$HASH_DE_EJEMPLO'),
(2,'Dra. Patricia Londoño','patricia.londono@clinica.com','$2b$10$HASH_DE_EJEMPLO'),
(2,'Dr. Hernán Quintero','hernan.quintero@clinica.com','$2b$10$HASH_DE_EJEMPLO'),
(3,'Luisa Barrera','luisa.barrera@farmacia.com','$2b$10$HASH_DE_EJEMPLO'),
(3,'Óscar Beltrán','oscar.beltran@farmacia.com','$2b$10$HASH_DE_EJEMPLO'),
(3,'Adriana Cortés','adriana.cortes@farmacia.com','$2b$10$HASH_DE_EJEMPLO'),
(3,'Jorge Escobar','jorge.escobar@farmacia.com','$2b$10$HASH_DE_EJEMPLO');

INSERT INTO paciente (id_cuenta, direccion, id_eps) VALUES
(1,'Cll 72 # 10-34, Bogotá',1),
(2,'Cra 7 # 45-12, Bogotá',2),
(3,'Av. Boyacá # 80-15, Bogotá',3),
(4,'Cll 127 # 20-45, Bogotá',4),
(5,'Cra 68 # 24-30, Bogotá',5),
(6,'Cll 53 # 14-22, Bogotá',6),
(7,'Cra 15 # 100-18, Bogotá',1),
(8,'Cll 26 Sur # 52-10, Bogotá',2),
(9,'Av. Cali # 45-60, Bogotá',3),
(10,'Cll 140 # 11-05, Bogotá',4),
(11,'Cra 50 # 5-80, Medellín',5),
(12,'Cll 10 # 38-25, Medellín',6),
(13,'Cra 80 # 33-14, Bogotá',1),
(14,'Cll 63 # 24-70, Bogotá',2),
(15,'Cra 19 # 82-40, Bogotá',3),
(16,'Av. 68 # 40-12, Bogotá',4),
(17,'Cll 116 # 7-15, Bogotá',5),
(18,'Cra 70 # 1-25, Medellín',6),
(19,'Cll 170 # 54-30, Bogotá',1),
(20,'Cra 30 # 45-03, Bogotá',2);

INSERT INTO medico (id_cuenta, registro_medico, id_especialidad) VALUES
(21,'RM-10234',1),(22,'RM-20871',2),(23,'RM-30456',3);

INSERT INTO farmaceutico (id_cuenta, registro_profesional, id_sede) VALUES
(24,'RF-4001',1),(25,'RF-4002',2),(26,'RF-4003',3),(27,'RF-4004',4);

INSERT INTO medicamento (nombre, principio_activo, concentracion, id_forma, requiere_formula) VALUES
('Acetaminofén','Paracetamol','500 mg',1,FALSE),
('Ibuprofeno','Ibuprofeno','400 mg',1,FALSE),
('Amoxicilina','Amoxicilina','500 mg',2,TRUE),
('Losartán','Losartán potásico','50 mg',1,TRUE),
('Metformina','Metformina','850 mg',1,TRUE),
('Omeprazol','Omeprazol','20 mg',2,FALSE),
('Atorvastatina','Atorvastatina','20 mg',1,TRUE),
('Loratadina','Loratadina','10 mg',1,FALSE),
('Salbutamol','Salbutamol','100 mcg/dosis',4,TRUE),
('Enalapril','Enalapril','10 mg',1,TRUE),
('Levotiroxina','Levotiroxina sódica','100 mcg',1,TRUE),
('Diclofenaco','Diclofenaco sódico','50 mg',1,TRUE),
('Azitromicina','Azitromicina','500 mg',1,TRUE),
('Cetirizina','Cetirizina','10 mg',1,FALSE),
('Amlodipino','Amlodipino','5 mg',1,TRUE),
('Hidroclorotiazida','Hidroclorotiazida','25 mg',1,TRUE),
('Naproxeno','Naproxeno','250 mg',1,TRUE),
('Ciprofloxacino','Ciprofloxacino','500 mg',1,TRUE),
('Prednisolona','Prednisolona','5 mg',1,TRUE),
('Insulina glargina','Insulina glargina','100 UI/ml',5,TRUE),
('Clonazepam','Clonazepam','0.5 mg',1,TRUE),
('Sertralina','Sertralina','50 mg',1,TRUE),
('Acetaminofén jarabe','Paracetamol','150 mg/5 ml',3,FALSE),
('Amoxicilina suspensión','Amoxicilina','250 mg/5 ml',3,TRUE),
('Metoclopramida','Metoclopramida','10 mg',1,TRUE);

-- Inventario: no todos los medicamentos estan en todas las sedes
INSERT INTO inventario (id_sede, id_medicamento, cantidad)
SELECT s.id_sede, m.id_medicamento, 10 + (m.id_medicamento * 7 + s.id_sede * 13) % 90
FROM sede s CROSS JOIN medicamento m
WHERE (m.id_medicamento + s.id_sede) % 4 <> 0;

-- Formulas
INSERT INTO formula (id_paciente, id_medico, fecha_emision, estado) VALUES
(1,21,'2026-11-10','reclamada'),
(2,21,'2026-11-12','reclamada'),
(3,22,'2026-11-15','vigente'),
(4,23,'2026-11-16','vigente'),
(5,21,'2026-11-18','reclamada'),
(6,22,'2026-11-20','vigente'),
(7,23,'2026-11-22','vigente'),
(8,21,'2026-11-24','vigente'),
(9,21,'2026-11-25','vigente'),
(10,22,'2026-11-26','vigente'),
(11,23,'2026-11-27','vigente'),
(12,21,'2026-11-28','vigente');

-- Dosificacion por persona
INSERT INTO formula_detalle (id_formula, id_medicamento, dosis, frecuencia_horas, duracion_dias, cantidad_total) VALUES
(1,3,'1 cápsula (500 mg)',8,7,21),
(1,1,'1 tableta (500 mg)',8,5,15),
(2,2,'1 tableta (400 mg)',8,5,15),
(2,6,'1 cápsula (20 mg)',24,14,14),
(3,5,'1 tableta (850 mg)',12,30,60),
(3,20,'10 UI subcutáneas en la noche',24,30,1),
(4,4,'1 tableta (50 mg)',12,30,60),
(4,15,'1 tableta (5 mg)',24,30,30),
(5,8,'1 tableta (10 mg)',24,10,10),
(5,1,'1 tableta (500 mg)',8,3,9),
(6,11,'1 tableta (100 mcg) en ayunas',24,90,90),
(7,7,'1 tableta (20 mg)',24,30,30),
(7,10,'1 tableta (10 mg)',12,30,60),
(8,13,'1 tableta (500 mg)',24,3,3),
(9,24,'5 ml (250 mg)',8,7,1),
(10,22,'1 tableta (50 mg)',24,30,30),
(10,21,'1 tableta (0.5 mg) en la noche',24,15,15),
(11,16,'1 tableta (25 mg)',24,30,30),
(11,4,'1 tableta (50 mg)',24,30,30),
(12,18,'1 tableta (500 mg)',12,7,14),
(12,25,'1 tableta (10 mg)',8,5,15);

-- Reclamaciones (recogidas)
INSERT INTO reclamacion (id_formula, id_sede, id_farmaceutico, fecha_programada, fecha_entrega, estado) VALUES
(1,1,24,'2026-11-11 10:00:00','2026-11-11 10:20:00','entregada'),
(2,2,25,'2026-11-13 15:00:00','2026-11-13 15:10:00','entregada'),
(3,3,NULL,'2026-12-02 09:00:00',NULL,'programada'),
(4,1,NULL,'2026-12-03 11:30:00',NULL,'programada'),
(5,3,26,'2026-11-19 08:30:00','2026-11-19 08:45:00','entregada'),
(6,2,NULL,'2026-11-23 14:00:00',NULL,'cancelada');
