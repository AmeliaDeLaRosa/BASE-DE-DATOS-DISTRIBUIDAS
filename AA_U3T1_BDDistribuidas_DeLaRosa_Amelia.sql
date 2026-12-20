/* ##########################################################################
   ADMINISTRACIÓN DE BASES DE DATOS - Unidad 3, Tema 1
   Actividad autónoma: Diseño, Fragmentación y Transaccionalidad en BDD
   Caso: TechAndes (Región Sierra / Región Costa)
   Autora: Amelia De La Rosa
   Motor : SQL Server 2025 Express (.\SQLEXPRESS) - SSMS 22
   Ejecutar completo (F5) o bloque por bloque, en el orden de las fases.
   ########################################################################## */

/* ==========================================================================
   FASE 1. CREACIÓN DE LOS NODOS REGIONALES
   Dos bases independientes en la misma instancia simulan dos servidores.
   ========================================================================== */
USE master;
GO
IF DB_ID(N'Nodo_Sierra') IS NOT NULL
BEGIN
    ALTER DATABASE Nodo_Sierra SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Nodo_Sierra;
END;
IF DB_ID(N'Nodo_Costa') IS NOT NULL
BEGIN
    ALTER DATABASE Nodo_Costa SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Nodo_Costa;
END;
GO
CREATE DATABASE Nodo_Sierra;   -- nodo regional Sierra (Quito, Riobamba, Cuenca...)
GO
CREATE DATABASE Nodo_Costa;    -- nodo regional Costa (Guayaquil, Manta, Machala...)
GO
-- Verificación: los dos nodos existen y están en línea
SELECT name            AS nodo,
       database_id     AS id_bd,
       state_desc      AS estado,
       recovery_model_desc AS modelo_recuperacion,
       create_date     AS fecha_creacion
FROM sys.databases
WHERE name IN (N'Nodo_Sierra', N'Nodo_Costa')
ORDER BY name DESC;
GO

/* ==========================================================================
   FASE 2. ESQUEMA Y FRAGMENTACIÓN (HORIZONTAL + VERTICAL)
   Entidad lógica: Empleados(ID, Nombre, Cedula, Region, Salario, HistorialMedico)
   - Horizontal: Region = 'Sierra' -> Nodo_Sierra | Region = 'Costa' -> Nodo_Costa
   - Vertical  : Operativo(ID, Nombre, Cedula, Region)
                 Confidencial(ID, Salario, HistorialMedico)  (misma PK)
   ========================================================================== */
-- ---------------------------------------------------------------- NODO SIERRA
USE Nodo_Sierra;
GO
CREATE TABLE dbo.Empleados_Operativo (
    ID      INT           NOT NULL CONSTRAINT PK_OpSierra PRIMARY KEY,
    Nombre  NVARCHAR(80)  NOT NULL,
    Cedula  CHAR(10)      NOT NULL CONSTRAINT UQ_OpSierra_Cedula UNIQUE,
    Region  NVARCHAR(10)  NOT NULL CONSTRAINT DF_OpSierra_Region DEFAULT N'Sierra',
    -- predicado de la fragmentación horizontal: solo empleados de la Sierra
    CONSTRAINT CK_OpSierra_Region CHECK (Region = N'Sierra'),
    -- rango de IDs del nodo (1000-1999) para que el ID sea único en toda la empresa
    CONSTRAINT CK_OpSierra_ID     CHECK (ID BETWEEN 1000 AND 1999),
    CONSTRAINT CK_OpSierra_Cedula CHECK (Cedula NOT LIKE '%[^0-9]%')
);
CREATE TABLE dbo.Empleados_Confidencial (
    ID              INT           NOT NULL CONSTRAINT PK_ConfSierra PRIMARY KEY,
    Salario         DECIMAL(10,2) NOT NULL,
    HistorialMedico NVARCHAR(300) NULL,
    -- vínculo del fragmento vertical con el operativo (misma clave primaria)
    CONSTRAINT FK_ConfSierra_Op FOREIGN KEY (ID) REFERENCES dbo.Empleados_Operativo (ID),
    -- regla del sistema financiero: salario mínimo USD 470
    CONSTRAINT CK_ConfSierra_Salario CHECK (Salario >= 470)
);
GO
INSERT INTO dbo.Empleados_Operativo (ID, Nombre, Cedula, Region) VALUES
 (1001, N'María Fernanda Guamán', '0604523187', N'Sierra'),
 (1002, N'Luis Alberto Cepeda',   '1716234509', N'Sierra'),
 (1003, N'Diana Carolina Yépez',  '0103987452', N'Sierra'),
 (1004, N'Jorge Andrés Paucar',   '1803456721', N'Sierra'),
 (1005, N'Sofía Elizabeth Ortiz', '0602871934', N'Sierra');
INSERT INTO dbo.Empleados_Confidencial (ID, Salario, HistorialMedico) VALUES
 (1001, 1850.00, N'Sin antecedentes'),
 (1002, 1320.50, N'Hipertensión controlada'),
 (1003,  980.00, N'Alergia a la penicilina'),
 (1004, 2400.00, N'Sin antecedentes'),
 (1005,  760.00, N'Asma leve');
GO
-- ---------------------------------------------------------------- NODO COSTA
USE Nodo_Costa;
GO
CREATE TABLE dbo.Empleados_Operativo (
    ID      INT           NOT NULL CONSTRAINT PK_OpCosta PRIMARY KEY,
    Nombre  NVARCHAR(80)  NOT NULL,
    Cedula  CHAR(10)      NOT NULL CONSTRAINT UQ_OpCosta_Cedula UNIQUE,
    Region  NVARCHAR(10)  NOT NULL CONSTRAINT DF_OpCosta_Region DEFAULT N'Costa',
    CONSTRAINT CK_OpCosta_Region CHECK (Region = N'Costa'),
    CONSTRAINT CK_OpCosta_ID     CHECK (ID BETWEEN 2000 AND 2999),
    CONSTRAINT CK_OpCosta_Cedula CHECK (Cedula NOT LIKE '%[^0-9]%')
);
CREATE TABLE dbo.Empleados_Confidencial (
    ID              INT           NOT NULL CONSTRAINT PK_ConfCosta PRIMARY KEY,
    Salario         DECIMAL(10,2) NOT NULL,
    HistorialMedico NVARCHAR(300) NULL,
    CONSTRAINT FK_ConfCosta_Op FOREIGN KEY (ID) REFERENCES dbo.Empleados_Operativo (ID),
    CONSTRAINT CK_ConfCosta_Salario CHECK (Salario >= 470)
);
GO
INSERT INTO dbo.Empleados_Operativo (ID, Nombre, Cedula, Region) VALUES
 (2001, N'Carlos Javier Mendoza',  '0923456781', N'Costa'),
 (2002, N'Andrea Paola Zambrano',  '1309876543', N'Costa'),
 (2003, N'Kevin Steven Alcívar',   '0915673428', N'Costa'),
 (2004, N'Gabriela Lisseth Vera',  '0704561239', N'Costa');
INSERT INTO dbo.Empleados_Confidencial (ID, Salario, HistorialMedico) VALUES
 (2001, 1540.00, N'Diabetes tipo 2'),
 (2002, 1100.00, N'Sin antecedentes'),
 (2003,  890.75, N'Lesión lumbar 2025'),
 (2004, 2150.00, N'Sin antecedentes');
GO
-- ---------------------------------------------------------------- VERIFICACIÓN
-- Las 4 tablas físicas que forman la entidad lógica Empleados
SELECT 'Nodo_Sierra' AS nodo, 'Empleados_Operativo' AS fragmento, COUNT(*) AS filas FROM Nodo_Sierra.dbo.Empleados_Operativo
UNION ALL SELECT 'Nodo_Sierra', 'Empleados_Confidencial', COUNT(*) FROM Nodo_Sierra.dbo.Empleados_Confidencial
UNION ALL SELECT 'Nodo_Costa',  'Empleados_Operativo',    COUNT(*) FROM Nodo_Costa.dbo.Empleados_Operativo
UNION ALL SELECT 'Nodo_Costa',  'Empleados_Confidencial', COUNT(*) FROM Nodo_Costa.dbo.Empleados_Confidencial;
GO

/* ==========================================================================
   FASE 2 (cont.). VALIDACIÓN DE LA FRAGMENTACIÓN
   Reglas de corrección: completitud, reconstrucción y disyunción.
   ========================================================================== */
USE Nodo_Sierra;
GO
-- Prueba 1: el predicado horizontal impide guardar un empleado de la Costa en la Sierra
DECLARE @msg NVARCHAR(400) = N'(sin error)';
BEGIN TRY
    INSERT INTO dbo.Empleados_Operativo (ID, Nombre, Cedula, Region)
    VALUES (1099, N'Empleado mal ubicado', '0911111111', N'Costa');
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Rechazado: error ', ERROR_NUMBER(), N' (viola CK_OpSierra_Region)');
    PRINT ERROR_MESSAGE();
END CATCH;

WITH Global_Op AS (            -- unión de los fragmentos horizontales (operativos)
    SELECT ID, Cedula FROM Nodo_Sierra.dbo.Empleados_Operativo
    UNION ALL
    SELECT ID, Cedula FROM Nodo_Costa.dbo.Empleados_Operativo
), Global_Conf AS (            -- unión de los fragmentos horizontales (confidenciales)
    SELECT ID FROM Nodo_Sierra.dbo.Empleados_Confidencial
    UNION ALL
    SELECT ID FROM Nodo_Costa.dbo.Empleados_Confidencial
)
SELECT N'1. Predicado horizontal (Costa en Nodo_Sierra)' AS regla,
       @msg AS resultado
UNION ALL
SELECT N'2. Disyunción: IDs repetidos entre nodos',
       CAST((SELECT COUNT(*) FROM (SELECT ID FROM Global_Op GROUP BY ID HAVING COUNT(*) > 1) d) AS NVARCHAR(10))
UNION ALL
SELECT N'3. Disyunción: cédulas repetidas entre nodos',
       CAST((SELECT COUNT(*) FROM (SELECT Cedula FROM Global_Op GROUP BY Cedula HAVING COUNT(*) > 1) d) AS NVARCHAR(10))
UNION ALL
SELECT N'4. Reconstrucción vertical: operativos sin ficha confidencial',
       CAST((SELECT COUNT(*) FROM Global_Op o WHERE NOT EXISTS (SELECT 1 FROM Global_Conf c WHERE c.ID = o.ID)) AS NVARCHAR(10))
UNION ALL
SELECT N'5. Reconstrucción vertical: fichas confidenciales huérfanas',
       CAST((SELECT COUNT(*) FROM Global_Conf c WHERE NOT EXISTS (SELECT 1 FROM Global_Op o WHERE o.ID = c.ID)) AS NVARCHAR(10))
UNION ALL
SELECT N'6. Completitud: total de empleados de la empresa',
       CAST((SELECT COUNT(*) FROM Global_Op) AS NVARCHAR(10));
GO

/* ==========================================================================
   FASE 3.1 TRANSPARENCIA DE DISTRIBUCIÓN: Vista_Global_Empleados
   Reconstruye la entidad lógica: JOIN (vertical) dentro de cada nodo y
   UNION ALL (horizontal) entre nodos. El analista no ve las 4 tablas.
   ========================================================================== */
USE Nodo_Sierra;
GO
-- Sinónimos: el fragmento remoto se usa con un nombre local (transparencia de localización).
-- Si mañana Nodo_Costa pasa a otro servidor, solo se cambia el sinónimo
-- (p. ej. SRV_COSTA.Nodo_Costa.dbo...) y la vista no se toca.
CREATE SYNONYM dbo.Costa_Operativo    FOR Nodo_Costa.dbo.Empleados_Operativo;
CREATE SYNONYM dbo.Costa_Confidencial FOR Nodo_Costa.dbo.Empleados_Confidencial;
GO
CREATE VIEW dbo.Vista_Global_Empleados
AS
    -- Fragmento Sierra (local): reconstrucción vertical por la clave primaria
    SELECT o.ID, o.Nombre, o.Cedula, o.Region, c.Salario, c.HistorialMedico
    FROM dbo.Empleados_Operativo   AS o
    JOIN dbo.Empleados_Confidencial AS c ON c.ID = o.ID
    UNION ALL
    -- Fragmento Costa (remoto, a través de los sinónimos)
    SELECT o.ID, o.Nombre, o.Cedula, o.Region, c.Salario, c.HistorialMedico
    FROM dbo.Costa_Operativo    AS o
    JOIN dbo.Costa_Confidencial AS c ON c.ID = o.ID;
GO
-- Lo único que necesita escribir el analista:
SELECT * FROM Vista_Global_Empleados ORDER BY ID;
GO

/* ==========================================================================
   FASE 3.2 REPLICACIÓN DEL CATÁLOGO Departamentos (réplica total, síncrona)
   Maestro: Nodo_Sierra  ->  Réplica: Nodo_Costa
   ========================================================================== */
USE Nodo_Costa;
GO
CREATE TABLE dbo.Departamentos (
    DeptoID            INT          NOT NULL CONSTRAINT PK_DeptoCosta PRIMARY KEY,
    NombreDepartamento NVARCHAR(60) NOT NULL CONSTRAINT UQ_DeptoCosta_Nombre UNIQUE
);
GO
USE Nodo_Sierra;
GO
CREATE TABLE dbo.Departamentos (
    DeptoID            INT          NOT NULL CONSTRAINT PK_DeptoSierra PRIMARY KEY,
    NombreDepartamento NVARCHAR(60) NOT NULL CONSTRAINT UQ_DeptoSierra_Nombre UNIQUE
);
GO
CREATE TRIGGER dbo.TR_Departamentos_Replicar
ON dbo.Departamentos
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    -- 1) DELETE: filas que salieron de la Sierra (o cuya clave cambió)
    DELETE r
    FROM Nodo_Costa.dbo.Departamentos AS r
    JOIN deleted AS d ON d.DeptoID = r.DeptoID
    WHERE NOT EXISTS (SELECT 1 FROM inserted AS i WHERE i.DeptoID = d.DeptoID);

    -- 2) UPDATE: filas que siguen existiendo con nuevos valores
    UPDATE r
    SET    r.NombreDepartamento = i.NombreDepartamento
    FROM   Nodo_Costa.dbo.Departamentos AS r
    JOIN   inserted AS i ON i.DeptoID = r.DeptoID;

    -- 3) INSERT: filas nuevas que todavía no existen en la Costa
    INSERT INTO Nodo_Costa.dbo.Departamentos (DeptoID, NombreDepartamento)
    SELECT i.DeptoID, i.NombreDepartamento
    FROM   inserted AS i
    WHERE  NOT EXISTS (SELECT 1 FROM Nodo_Costa.dbo.Departamentos AS r WHERE r.DeptoID = i.DeptoID);
    -- El trigger corre dentro de la misma transacción del INSERT/UPDATE/DELETE original:
    -- si la escritura en la Costa falla, también se deshace el cambio en la Sierra.
END;
GO
-- ---------------------------------------------------------------- PRUEBAS
-- INSERT (carga inicial del catálogo, solo se escribe en la Sierra)
INSERT INTO dbo.Departamentos (DeptoID, NombreDepartamento) VALUES
 (10, N'Talento Humano'), (20, N'Finanzas'), (30, N'Tecnología'),
 (40, N'Ventas'), (50, N'Logística');
-- UPDATE
UPDATE dbo.Departamentos SET NombreDepartamento = N'Tecnologías de la Información' WHERE DeptoID = 30;
-- DELETE
DELETE FROM dbo.Departamentos WHERE DeptoID = 50;
-- Un INSERT más después de las pruebas
INSERT INTO dbo.Departamentos (DeptoID, NombreDepartamento) VALUES (60, N'Seguridad y Salud Ocupacional');
GO
-- Comparación lado a lado: Sierra (maestro) vs Costa (réplica)
SELECT COALESCE(s.DeptoID, c.DeptoID) AS DeptoID,
       s.NombreDepartamento           AS Sierra_maestro,
       c.NombreDepartamento           AS Costa_replica,
       CASE WHEN s.NombreDepartamento = c.NombreDepartamento THEN N'Sincronizado'
            ELSE N'DIFERENTE' END     AS estado
FROM Nodo_Sierra.dbo.Departamentos AS s
FULL JOIN Nodo_Costa.dbo.Departamentos AS c ON c.DeptoID = s.DeptoID
ORDER BY DeptoID;
GO

/* ==========================================================================
   FASE 3.2 (cont.). COMPORTAMIENTO DE LA REPLICACIÓN SÍNCRONA
   A) conflicto en la réplica   B) nodo Costa caído   C) enlace lento
   ========================================================================== */
USE Nodo_Sierra;
GO
SET NOCOUNT ON;
DECLARE @r TABLE (prueba NVARCHAR(60), duracion_ms INT, resultado NVARCHAR(300));
DECLARE @t0 DATETIME2, @msg NVARCHAR(300);

-- Línea base: inserción normal
SET @t0 = SYSDATETIME();
INSERT INTO dbo.Departamentos VALUES (70, N'Marketing');
INSERT INTO @r VALUES (N'0. Inserción normal (DeptoID 70)', DATEDIFF(ms, @t0, SYSDATETIME()), N'OK, replicado en la Costa');

-- A) Conflicto: alguien escribió directamente en la réplica de la Costa
INSERT INTO Nodo_Costa.dbo.Departamentos VALUES (99, N'Auditoría');
SET @t0 = SYSDATETIME(); SET @msg = N'OK';
BEGIN TRY
    INSERT INTO dbo.Departamentos VALUES (80, N'Auditoría');  -- choca con UNIQUE en la Costa
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N' (UNIQUE en la Costa): INSERT anulado en la Sierra');
    PRINT CONCAT(N'[A] ', LEFT(ERROR_MESSAGE(), CHARINDEX(N'.', ERROR_MESSAGE())));
END CATCH;
INSERT INTO @r VALUES (N'A. Conflicto en la réplica (DeptoID 80)', DATEDIFF(ms, @t0, SYSDATETIME()), @msg);
DELETE FROM Nodo_Costa.dbo.Departamentos WHERE DeptoID = 99;  -- se limpia el conflicto

-- B) Nodo Costa fuera de línea (simula caída del enlace / del servidor)
ALTER DATABASE Nodo_Costa SET OFFLINE WITH ROLLBACK IMMEDIATE;
SET @t0 = SYSDATETIME(); SET @msg = N'OK';
BEGIN TRY
    INSERT INTO dbo.Departamentos VALUES (90, N'Compras');
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N' (Costa offline): INSERT rechazado en la Sierra');
    PRINT CONCAT(N'[B] ', LEFT(ERROR_MESSAGE(), CHARINDEX(N'.', ERROR_MESSAGE())));
END CATCH;
INSERT INTO @r VALUES (N'B. Nodo_Costa OFFLINE (DeptoID 90)', DATEDIFF(ms, @t0, SYSDATETIME()), @msg);
ALTER DATABASE Nodo_Costa SET ONLINE;

-- C) Enlace lento: un segundo trigger de prueba agrega 3 s de "latencia de red"
EXEC (N'CREATE TRIGGER dbo.TR_Simular_Latencia ON dbo.Departamentos AFTER INSERT
        AS BEGIN WAITFOR DELAY ''00:00:03''; END;');
SET @t0 = SYSDATETIME();
INSERT INTO dbo.Departamentos VALUES (100, N'Atención al Cliente');
INSERT INTO @r VALUES (N'C. Enlace lento de 3 s (DeptoID 100)', DATEDIFF(ms, @t0, SYSDATETIME()), N'OK, pero el usuario esperó ~3 s');
DROP TRIGGER dbo.TR_Simular_Latencia;

-- Resultado de las pruebas + estado final de ambos nodos
SELECT r.*,
       (SELECT COUNT(*) FROM Nodo_Sierra.dbo.Departamentos) AS filas_sierra,
       (SELECT COUNT(*) FROM Nodo_Costa.dbo.Departamentos)  AS filas_costa
FROM @r AS r;
GO

/* ==========================================================================
   FASE 3.3 REPLICACIÓN PARCIAL (ASÍNCRONA) Y TRANSPARENCIA DE REPLICACIÓN
   La Costa recibe solo un subconjunto de columnas de la Sierra
   (ID, Nombre, Region): ni cédula ni datos confidenciales.
   Se refresca bajo demanda (instantánea), no en cada cambio.
   ========================================================================== */
USE Nodo_Costa;
GO
SET NOCOUNT ON;
CREATE TABLE dbo.Directorio_Sierra (          -- réplica parcial (proyección)
    ID          INT          NOT NULL PRIMARY KEY,
    Nombre      NVARCHAR(80) NOT NULL,
    Region      NVARCHAR(10) NOT NULL,
    Sincronizado DATETIME2(0) NOT NULL
);
GO
CREATE PROCEDURE dbo.sp_Refrescar_Directorio_Sierra
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRANSACTION;
        DELETE FROM dbo.Directorio_Sierra;
        INSERT INTO dbo.Directorio_Sierra (ID, Nombre, Region, Sincronizado)
        SELECT ID, Nombre, Region, SYSDATETIME() FROM Nodo_Sierra.dbo.Empleados_Operativo;
    COMMIT;
END;
GO
EXEC dbo.sp_Refrescar_Directorio_Sierra;      -- 1ª sincronización
GO
-- Se contrata a alguien en la Sierra DESPUÉS de la sincronización
INSERT INTO Nodo_Sierra.dbo.Empleados_Operativo  VALUES (1006, N'Pablo Esteban Andrade', '1712349876', N'Sierra');
INSERT INTO Nodo_Sierra.dbo.Empleados_Confidencial VALUES (1006, 1275.00, N'Sin antecedentes');
GO
DECLARE @antes INT = (SELECT COUNT(*) FROM dbo.Directorio_Sierra);
EXEC dbo.sp_Refrescar_Directorio_Sierra;      -- 2ª sincronización (programada)
DECLARE @despues INT = (SELECT COUNT(*) FROM dbo.Directorio_Sierra);

-- Comparativa total vs parcial + transparencia de replicación
SELECT N'Departamentos' AS replica,
       (SELECT COUNT(*) FROM Nodo_Sierra.dbo.Departamentos) AS filas_origen,
       (SELECT COUNT(*) FROM Nodo_Costa.dbo.Departamentos)  AS filas_replica,
       N'Total y síncrona: siempre igual' AS observacion
UNION ALL
SELECT N'Directorio_Sierra - antes',
       (SELECT COUNT(*) FROM Nodo_Sierra.dbo.Empleados_Operativo), @antes,
       N'Parcial y asíncrona: falta el 1006'
UNION ALL
SELECT N'Directorio_Sierra - después',
       (SELECT COUNT(*) FROM Nodo_Sierra.dbo.Empleados_Operativo), @despues,
       N'Consistencia eventual tras refrescar';

-- Transparencia de replicación: en cada nodo se consulta el mismo nombre local
SELECT N'Consultado en Nodo_Costa' AS origen, DeptoID, NombreDepartamento FROM dbo.Departamentos
ORDER BY DeptoID;
GO

/* ==========================================================================
   FASE 4. SIMULACIÓN DEL PROTOCOLO 2PC: CONTRATACIÓN EN Nodo_Costa
   Participantes: tabla operativa (P1) y tabla confidencial (P2).
   Coordinador : el bloque TRY...CATCH que decide COMMIT o ROLLBACK.
   ========================================================================== */
USE Nodo_Costa;
GO
-- Bitácora del coordinador (se escribe FUERA de la transacción para no perderse)
CREATE TABLE dbo.Log_2PC (
    LogID     INT IDENTITY PRIMARY KEY,
    Fecha     DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    Empleado  INT           NOT NULL,
    Fase      NVARCHAR(40)  NOT NULL,
    Decision  NVARCHAR(10)  NOT NULL,
    Detalle   NVARCHAR(300) NULL
);
GO
CREATE PROCEDURE dbo.sp_Contratar_Empleado_2PC
    @ID INT, @Nombre NVARCHAR(80), @Cedula CHAR(10),
    @Salario DECIMAL(10,2), @Historial NVARCHAR(300)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;                 -- cualquier error deja la transacción no confirmable
    DECLARE @fase NVARCHAR(40) = N'Inicio';
    BEGIN TRY
        BEGIN TRANSACTION Contratacion;           -- inicio de la transacción global
        -- ===== FASE 1: PREPARACIÓN (cada participante intenta su trabajo y "vota") =====
        SET @fase = N'Preparación P1 - Operativo';
        INSERT INTO dbo.Empleados_Operativo (ID, Nombre, Cedula, Region)
        VALUES (@ID, @Nombre, @Cedula, N'Costa');
        PRINT CONCAT(N'[PREPARE] P1 Operativo     -> VOTO SÍ (ID ', @ID, N')');

        SET @fase = N'Preparación P2 - Confidencial';
        INSERT INTO dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
        VALUES (@ID, @Salario, @Historial);
        PRINT CONCAT(N'[PREPARE] P2 Confidencial  -> VOTO SÍ (ID ', @ID, N')');

        -- ===== FASE 2: DECISIÓN =====
        SET @fase = N'Decisión';
        IF XACT_STATE() = 1                       -- todos votaron SÍ
        BEGIN
            COMMIT TRANSACTION Contratacion;
            PRINT N'[DECISIÓN] Todos votaron SÍ -> COMMIT global';
            INSERT INTO dbo.Log_2PC (Empleado, Fase, Decision, Detalle)
            VALUES (@ID, N'Decisión', N'COMMIT', N'Operativo y confidencial confirmados');
        END
    END TRY
    BEGIN CATCH
        -- Algún participante votó NO: se aborta TODO
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        PRINT CONCAT(N'[DECISIÓN] Voto NO en "', @fase, N'" -> ROLLBACK global');
        PRINT CONCAT(N'           Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
        INSERT INTO dbo.Log_2PC (Empleado, Fase, Decision, Detalle)
        VALUES (@ID, @fase, N'ROLLBACK', CONCAT(N'Error ', ERROR_NUMBER(), N': ', LEFT(ERROR_MESSAGE(), CHARINDEX(N'.', ERROR_MESSAGE()))));
    END CATCH;
END;
GO
-- ---------------------------------------------------------------- CASOS DE PRUEBA
PRINT N'===== Caso 1: contratación válida =====';
EXEC dbo.sp_Contratar_Empleado_2PC 2005, N'Valeria Monserrate Cedeño', '1312457896', 1380.00, N'Sin antecedentes';

PRINT N'===== Caso 2: ID duplicado (2001 ya existe) =====';
EXEC dbo.sp_Contratar_Empleado_2PC 2001, N'Ricardo Duplicado Pérez', '0912121212', 1200.00, N'Sin antecedentes';

PRINT N'===== Caso 3: salario rechazado por el sistema financiero (USD 300 < 470) =====';
EXEC dbo.sp_Contratar_Empleado_2PC 2006, N'Joselyn Andrea Macías', '0956781234', 300.00, N'Sin antecedentes';
GO
-- ---------------------------------------------------------------- VERIFICACIÓN
SELECT LogID, Empleado, Fase, Decision, Detalle FROM dbo.Log_2PC ORDER BY LogID;

SELECT N'Empleado 2005 (caso 1)' AS comprobacion,
       (SELECT COUNT(*) FROM dbo.Empleados_Operativo   WHERE ID = 2005) AS en_operativo,
       (SELECT COUNT(*) FROM dbo.Empleados_Confidencial WHERE ID = 2005) AS en_confidencial
UNION ALL
SELECT N'Empleado 2006 (caso 3: P1 sí insertó, P2 falló)',
       (SELECT COUNT(*) FROM dbo.Empleados_Operativo   WHERE ID = 2006),
       (SELECT COUNT(*) FROM dbo.Empleados_Confidencial WHERE ID = 2006)
UNION ALL
SELECT N'Registros huérfanos en la Costa',
       (SELECT COUNT(*) FROM dbo.Empleados_Operativo o WHERE NOT EXISTS (SELECT 1 FROM dbo.Empleados_Confidencial c WHERE c.ID = o.ID)),
       (SELECT COUNT(*) FROM dbo.Empleados_Confidencial c WHERE NOT EXISTS (SELECT 1 FROM dbo.Empleados_Operativo o WHERE o.ID = c.ID));
GO

/* ==========================================================================
   FASE 4 (extensión). TRANSACCIÓN QUE CRUZA LOS DOS NODOS
   Traslado de un empleado de la Sierra a la Costa: 4 escrituras en 2 bases
   (borrar en Nodo_Sierra + insertar en Nodo_Costa) que deben ser atómicas.
   ========================================================================== */
USE Nodo_Sierra;
GO
CREATE PROCEDURE dbo.sp_Trasladar_a_Costa @IdSierra INT, @IdCosta INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION Traslado;
        -- PREPARE en el participante Costa (copiar los datos al nuevo nodo)
        INSERT INTO Nodo_Costa.dbo.Empleados_Operativo (ID, Nombre, Cedula, Region)
        SELECT @IdCosta, Nombre, Cedula, N'Costa' FROM dbo.Empleados_Operativo WHERE ID = @IdSierra;
        IF @@ROWCOUNT = 0 THROW 50001, N'El empleado no existe en Nodo_Sierra', 1;
        INSERT INTO Nodo_Costa.dbo.Empleados_Confidencial (ID, Salario, HistorialMedico)
        SELECT @IdCosta, Salario, HistorialMedico FROM dbo.Empleados_Confidencial WHERE ID = @IdSierra;
        -- PREPARE en el participante Sierra (retirar los datos del nodo de origen)
        DELETE FROM dbo.Empleados_Confidencial WHERE ID = @IdSierra;
        DELETE FROM dbo.Empleados_Operativo   WHERE ID = @IdSierra;
        -- DECISIÓN
        COMMIT TRANSACTION Traslado;
        PRINT CONCAT(N'COMMIT: ', @IdSierra, N' (Sierra) ahora es ', @IdCosta, N' (Costa)');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        PRINT CONCAT(N'ROLLBACK del traslado ', @IdSierra, N' -> ', @IdCosta, N'. Error ',
                     ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;
END;
GO
EXEC dbo.sp_Trasladar_a_Costa @IdSierra = 1003, @IdCosta = 2001;  -- falla: 2001 ya existe en la Costa
EXEC dbo.sp_Trasladar_a_Costa @IdSierra = 1005, @IdCosta = 2007;  -- éxito
GO
-- La vista global sigue mostrando a todos: 1003 no se perdió y 1005 aparece como 2007
SELECT * FROM Vista_Global_Empleados ORDER BY ID;
GO
