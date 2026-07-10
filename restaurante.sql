/* ============================================================
   PROYECTO: SISTEMA DE PEDIDOS DE RESTAURANTE
   Carrera: Ingenieria de Ciberseguridad
   Base de datos: RestauranteAvance1
   Motor: Microsoft SQL Server

   Incluye los temas trabajados en PC03 y PC04:
   - Tablas relacionadas con claves primarias y foraneas.
   - Consultas JOIN.
   - Vista.
   - Funcion escalar.
   - Funcion tabla.
   - Trigger AFTER INSERT para actualizar inventario.
   - Trigger AFTER UPDATE con mensaje de control.
   - Procedimientos almacenados.
   - Transaccion con tres registros: todo se graba o nada se graba.
   - Historial de movimientos para auditoria basica de inventario.
   ============================================================ */

IF DB_ID('RestauranteAvance1') IS NULL
BEGIN
    EXEC('CREATE DATABASE RestauranteAvance1');
END;
GO

USE RestauranteAvance1;
GO

/* ============================================================
   1. TABLAS
   ============================================================ */

IF OBJECT_ID('dbo.Cliente', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Cliente (
        id_cliente INT IDENTITY(1,1) NOT NULL,
        nombre VARCHAR(100) NOT NULL,
        telefono VARCHAR(20) NULL,
        correo VARCHAR(120) NULL,
        fecha_registro DATETIME2(0) NOT NULL
            CONSTRAINT DF_Cliente_fecha_registro DEFAULT SYSDATETIME(),
        CONSTRAINT PK_Cliente PRIMARY KEY (id_cliente),
        CONSTRAINT UQ_Cliente_telefono UNIQUE (telefono)
    );
END;
GO

IF COL_LENGTH('dbo.Cliente', 'correo') IS NULL
BEGIN
    ALTER TABLE dbo.Cliente ADD correo VARCHAR(120) NULL;
END;
GO

IF COL_LENGTH('dbo.Cliente', 'fecha_registro') IS NULL
BEGIN
    ALTER TABLE dbo.Cliente
    ADD fecha_registro DATETIME2(0) NOT NULL
        CONSTRAINT DF_Cliente_fecha_registro DEFAULT SYSDATETIME();
END;
GO

IF OBJECT_ID('dbo.Plato', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Plato (
        id_plato INT IDENTITY(1,1) NOT NULL,
        nombre VARCHAR(100) NOT NULL,
        categoria VARCHAR(60) NOT NULL
            CONSTRAINT DF_Plato_categoria DEFAULT 'Carta',
        precio DECIMAL(10,2) NOT NULL,
        stock_actual INT NOT NULL
            CONSTRAINT DF_Plato_stock_actual DEFAULT 0,
        activo BIT NOT NULL
            CONSTRAINT DF_Plato_activo DEFAULT 1,
        fecha_registro DATETIME2(0) NOT NULL
            CONSTRAINT DF_Plato_fecha_registro DEFAULT SYSDATETIME(),
        CONSTRAINT PK_Plato PRIMARY KEY (id_plato),
        CONSTRAINT UQ_Plato_nombre UNIQUE (nombre),
        CONSTRAINT CK_Plato_precio CHECK (precio > 0),
        CONSTRAINT CK_Plato_stock CHECK (stock_actual >= 0)
    );
END;
GO

IF COL_LENGTH('dbo.Plato', 'categoria') IS NULL
BEGIN
    ALTER TABLE dbo.Plato
    ADD categoria VARCHAR(60) NOT NULL
        CONSTRAINT DF_Plato_categoria DEFAULT 'Carta';
END;
GO

IF COL_LENGTH('dbo.Plato', 'activo') IS NULL
BEGIN
    ALTER TABLE dbo.Plato
    ADD activo BIT NOT NULL
        CONSTRAINT DF_Plato_activo DEFAULT 1;
END;
GO

IF COL_LENGTH('dbo.Plato', 'fecha_registro') IS NULL
BEGIN
    ALTER TABLE dbo.Plato
    ADD fecha_registro DATETIME2(0) NOT NULL
        CONSTRAINT DF_Plato_fecha_registro DEFAULT SYSDATETIME();
END;
GO

IF OBJECT_ID('dbo.Pedido', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Pedido (
        id_pedido INT IDENTITY(1,1) NOT NULL,
        id_cliente INT NOT NULL,
        id_plato INT NOT NULL,
        cantidad INT NOT NULL,
        precio_unitario DECIMAL(10,2) NULL,
        estado VARCHAR(20) NOT NULL
            CONSTRAINT DF_Pedido_estado DEFAULT 'REGISTRADO',
        fecha_pedido DATETIME2(0) NOT NULL
            CONSTRAINT DF_Pedido_fecha_pedido DEFAULT SYSDATETIME(),
        CONSTRAINT PK_Pedido PRIMARY KEY (id_pedido),
        CONSTRAINT FK_Pedido_Cliente FOREIGN KEY (id_cliente)
            REFERENCES dbo.Cliente(id_cliente),
        CONSTRAINT FK_Pedido_Plato FOREIGN KEY (id_plato)
            REFERENCES dbo.Plato(id_plato),
        CONSTRAINT CK_Pedido_cantidad CHECK (cantidad > 0),
        CONSTRAINT CK_Pedido_estado CHECK (estado IN ('REGISTRADO', 'ANULADO'))
    );
END;
GO

IF COL_LENGTH('dbo.Pedido', 'precio_unitario') IS NULL
BEGIN
    ALTER TABLE dbo.Pedido ADD precio_unitario DECIMAL(10,2) NULL;
END;
GO

IF COL_LENGTH('dbo.Pedido', 'estado') IS NULL
BEGIN
    ALTER TABLE dbo.Pedido
    ADD estado VARCHAR(20) NOT NULL
        CONSTRAINT DF_Pedido_estado DEFAULT 'REGISTRADO';
END;
GO

IF OBJECT_ID('dbo.HistorialMovimiento', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.HistorialMovimiento (
        id_movimiento INT IDENTITY(1,1) NOT NULL,
        id_plato INT NOT NULL,
        tipo_movimiento VARCHAR(10) NOT NULL,
        cantidad INT NOT NULL,
        motivo VARCHAR(150) NOT NULL,
        fecha_movimiento DATETIME2(0) NOT NULL
            CONSTRAINT DF_HistorialMovimiento_fecha DEFAULT SYSDATETIME(),
        usuario_bd SYSNAME NOT NULL
            CONSTRAINT DF_HistorialMovimiento_usuario DEFAULT SUSER_SNAME(),
        CONSTRAINT PK_HistorialMovimiento PRIMARY KEY (id_movimiento),
        CONSTRAINT FK_HistorialMovimiento_Plato FOREIGN KEY (id_plato)
            REFERENCES dbo.Plato(id_plato),
        CONSTRAINT CK_HistorialMovimiento_tipo
            CHECK (tipo_movimiento IN ('INGRESO', 'SALIDA', 'AJUSTE')),
        CONSTRAINT CK_HistorialMovimiento_cantidad CHECK (cantidad > 0)
    );
END;
GO

IF OBJECT_ID('dbo.AuditoriaPedido', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.AuditoriaPedido (
        id_auditoria INT IDENTITY(1,1) NOT NULL,
        id_pedido INT NULL,
        accion VARCHAR(30) NOT NULL,
        detalle VARCHAR(250) NOT NULL,
        usuario_bd SYSNAME NOT NULL
            CONSTRAINT DF_AuditoriaPedido_usuario DEFAULT SUSER_SNAME(),
        fecha_auditoria DATETIME2(0) NOT NULL
            CONSTRAINT DF_AuditoriaPedido_fecha DEFAULT SYSDATETIME(),
        CONSTRAINT PK_AuditoriaPedido PRIMARY KEY (id_auditoria)
    );
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_Pedido_cliente'
      AND object_id = OBJECT_ID('dbo.Pedido')
)
BEGIN
    CREATE INDEX IX_Pedido_cliente ON dbo.Pedido(id_cliente);
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_Pedido_plato'
      AND object_id = OBJECT_ID('dbo.Pedido')
)
BEGIN
    CREATE INDEX IX_Pedido_plato ON dbo.Pedido(id_plato);
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_HistorialMovimiento_plato'
      AND object_id = OBJECT_ID('dbo.HistorialMovimiento')
)
BEGIN
    CREATE INDEX IX_HistorialMovimiento_plato ON dbo.HistorialMovimiento(id_plato);
END;
GO

/* ============================================================
   2. DATOS INICIALES
   ============================================================ */

IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE telefono = '987654321')
BEGIN
    INSERT INTO dbo.Cliente (nombre, telefono, correo)
    VALUES ('Juan Perez', '987654321', 'juan.perez@correo.com');
END;

IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE telefono = '986111222')
BEGIN
    INSERT INTO dbo.Cliente (nombre, telefono, correo)
    VALUES ('Maria Lopez', '986111222', 'maria.lopez@correo.com');
END;

IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE telefono = '985333444')
BEGIN
    INSERT INTO dbo.Cliente (nombre, telefono, correo)
    VALUES ('Carlos Ruiz', '985333444', 'carlos.ruiz@correo.com');
END;
GO

/* Transaccion PC04: los tres platos se guardan juntos o no se guarda ninguno. */
BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (SELECT 1 FROM dbo.Plato WHERE nombre = 'Lomo Saltado')
    BEGIN
        INSERT INTO dbo.Plato (nombre, categoria, precio, stock_actual)
        VALUES ('Lomo Saltado', 'Criollo', 25.00, 20);
    END;

    IF NOT EXISTS (SELECT 1 FROM dbo.Plato WHERE nombre = 'Ceviche')
    BEGIN
        INSERT INTO dbo.Plato (nombre, categoria, precio, stock_actual)
        VALUES ('Ceviche', 'Marino', 30.00, 15);
    END;

    IF NOT EXISTS (SELECT 1 FROM dbo.Plato WHERE nombre = 'Aji de Gallina')
    BEGIN
        INSERT INTO dbo.Plato (nombre, categoria, precio, stock_actual)
        VALUES ('Aji de Gallina', 'Criollo', 22.00, 18);
    END;

    COMMIT TRANSACTION;
    PRINT 'Transaccion correcta: los tres platos base fueron revisados.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    PRINT 'Error: no se guardo ningun plato de la transaccion.';
    SELECT ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* ============================================================
   3. VISTAS
   ============================================================ */

CREATE OR ALTER VIEW dbo.vw_DetallePedidos
AS
SELECT
    PE.id_pedido,
    C.id_cliente,
    C.nombre AS cliente,
    C.telefono,
    P.id_plato,
    P.nombre AS plato,
    P.categoria,
    PE.cantidad,
    ISNULL(PE.precio_unitario, P.precio) AS precio,
    PE.cantidad * ISNULL(PE.precio_unitario, P.precio) AS total,
    PE.estado,
    PE.fecha_pedido
FROM dbo.Pedido AS PE
INNER JOIN dbo.Cliente AS C
    ON PE.id_cliente = C.id_cliente
INNER JOIN dbo.Plato AS P
    ON PE.id_plato = P.id_plato;
GO

CREATE OR ALTER VIEW dbo.vw_EstadoInventario
AS
SELECT
    P.id_plato,
    P.nombre,
    P.categoria,
    P.precio,
    P.stock_actual,
    CASE
        WHEN P.stock_actual = 0 THEN 'SIN STOCK'
        WHEN P.stock_actual <= 5 THEN 'STOCK BAJO'
        ELSE 'DISPONIBLE'
    END AS estado_stock,
    P.activo
FROM dbo.Plato AS P;
GO

/* ============================================================
   4. FUNCIONES
   ============================================================ */

CREATE OR ALTER FUNCTION dbo.fn_CantidadPedidosCliente
(
    @id_cliente INT
)
RETURNS INT
AS
BEGIN
    DECLARE @cantidad INT;

    SELECT @cantidad = COUNT(*)
    FROM dbo.Pedido
    WHERE id_cliente = @id_cliente
      AND estado = 'REGISTRADO';

    RETURN ISNULL(@cantidad, 0);
END;
GO

/* PC04: recibe el nombre del producto/plato y cuenta sus movimientos. */
CREATE OR ALTER FUNCTION dbo.fn_CantidadMovimientosPlato
(
    @nombre_plato VARCHAR(100)
)
RETURNS INT
AS
BEGIN
    DECLARE @cantidad INT;

    SELECT @cantidad = COUNT(*)
    FROM dbo.HistorialMovimiento AS H
    INNER JOIN dbo.Plato AS P
        ON H.id_plato = P.id_plato
    WHERE P.nombre = @nombre_plato;

    RETURN ISNULL(@cantidad, 0);
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_PlatoPorId
(
    @id_plato INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        id_plato,
        nombre,
        categoria,
        precio,
        stock_actual,
        activo
    FROM dbo.Plato
    WHERE id_plato = @id_plato
);
GO

/* ============================================================
   5. TRIGGERS
   ============================================================ */

CREATE OR ALTER TRIGGER dbo.trg_HistorialMovimiento_ActualizarStock
ON dbo.HistorialMovimiento
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM dbo.Plato AS P
        INNER JOIN (
            SELECT
                id_plato,
                SUM(CASE WHEN tipo_movimiento = 'SALIDA' THEN cantidad ELSE 0 END) AS salidas
            FROM inserted
            GROUP BY id_plato
        ) AS I
            ON P.id_plato = I.id_plato
        WHERE P.stock_actual < I.salidas
    )
    BEGIN
        RAISERROR('Stock insuficiente para registrar el movimiento.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    UPDATE P
    SET P.stock_actual = P.stock_actual
        + I.ingresos
        - I.salidas
        + I.ajustes
    FROM dbo.Plato AS P
    INNER JOIN (
        SELECT
            id_plato,
            SUM(CASE WHEN tipo_movimiento = 'INGRESO' THEN cantidad ELSE 0 END) AS ingresos,
            SUM(CASE WHEN tipo_movimiento = 'SALIDA' THEN cantidad ELSE 0 END) AS salidas,
            SUM(CASE WHEN tipo_movimiento = 'AJUSTE' THEN cantidad ELSE 0 END) AS ajustes
        FROM inserted
        GROUP BY id_plato
    ) AS I
        ON P.id_plato = I.id_plato;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_Pedido_RegistrarSalidaStock
ON dbo.Pedido
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM dbo.Plato AS P
        INNER JOIN (
            SELECT id_plato, SUM(cantidad) AS cantidad_solicitada
            FROM inserted
            GROUP BY id_plato
        ) AS I
            ON P.id_plato = I.id_plato
        WHERE P.stock_actual < I.cantidad_solicitada
    )
    BEGIN
        RAISERROR('Stock insuficiente para realizar el pedido.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    UPDATE PE
    SET precio_unitario = P.precio
    FROM dbo.Pedido AS PE
    INNER JOIN inserted AS I
        ON PE.id_pedido = I.id_pedido
    INNER JOIN dbo.Plato AS P
        ON I.id_plato = P.id_plato
    WHERE PE.precio_unitario IS NULL;

    INSERT INTO dbo.HistorialMovimiento (id_plato, tipo_movimiento, cantidad, motivo)
    SELECT
        id_plato,
        'SALIDA',
        cantidad,
        CONCAT('Salida por pedido ', id_pedido)
    FROM inserted;

    INSERT INTO dbo.AuditoriaPedido (id_pedido, accion, detalle)
    SELECT
        id_pedido,
        'REGISTRO',
        CONCAT('Pedido registrado para cliente ', id_cliente, ' y plato ', id_plato)
    FROM inserted;
END;
GO

/* PC03: mensaje de control cuando se actualiza una tabla. */
CREATE OR ALTER TRIGGER dbo.trg_Plato_TablaActualizada
ON dbo.Plato
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    PRINT 'tabla actualizada: Plato';
END;
GO

/* ============================================================
   6. PROCEDIMIENTOS ALMACENADOS
   ============================================================ */

CREATE OR ALTER PROCEDURE dbo.sp_RegistrarPedido
    @id_cliente INT,
    @id_plato INT,
    @cantidad INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @cantidad <= 0
    BEGIN
        RAISERROR('La cantidad debe ser mayor que cero.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @id_cliente)
    BEGIN
        RAISERROR('El cliente no existe.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (SELECT 1 FROM dbo.Plato WHERE id_plato = @id_plato AND activo = 1)
    BEGIN
        RAISERROR('El plato no existe o no esta activo.', 16, 1);
        RETURN;
    END;

    BEGIN TRANSACTION;

    INSERT INTO dbo.Pedido (id_cliente, id_plato, cantidad)
    VALUES (@id_cliente, @id_plato, @cantidad);

    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_RegistrarIngresoStock
    @id_plato INT,
    @cantidad INT,
    @motivo VARCHAR(150)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @cantidad <= 0
    BEGIN
        RAISERROR('La cantidad de ingreso debe ser mayor que cero.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (SELECT 1 FROM dbo.Plato WHERE id_plato = @id_plato)
    BEGIN
        RAISERROR('El plato no existe.', 16, 1);
        RETURN;
    END;

    INSERT INTO dbo.HistorialMovimiento (id_plato, tipo_movimiento, cantidad, motivo)
    VALUES (@id_plato, 'INGRESO', @cantidad, @motivo);
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_RegistrarCliente
    @nombre VARCHAR(100),
    @telefono VARCHAR(20) = NULL,
    @correo VARCHAR(120) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF LTRIM(RTRIM(ISNULL(@nombre, ''))) = ''
    BEGIN
        RAISERROR('El nombre del cliente es obligatorio.', 16, 1);
        RETURN;
    END;

    INSERT INTO dbo.Cliente (nombre, telefono, correo)
    VALUES (@nombre, @telefono, @correo);
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_RegistrarPlato
    @nombre VARCHAR(100),
    @categoria VARCHAR(60),
    @precio DECIMAL(10,2),
    @stock_inicial INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF LTRIM(RTRIM(ISNULL(@nombre, ''))) = ''
    BEGIN
        RAISERROR('El nombre del plato es obligatorio.', 16, 1);
        RETURN;
    END;

    IF @precio <= 0 OR @stock_inicial < 0
    BEGIN
        RAISERROR('El precio debe ser positivo y el stock no puede ser negativo.', 16, 1);
        RETURN;
    END;

    INSERT INTO dbo.Plato (nombre, categoria, precio, stock_actual)
    VALUES (@nombre, ISNULL(NULLIF(@categoria, ''), 'Carta'), @precio, @stock_inicial);
END;
GO

/* ============================================================
   7. PEDIDOS Y MOVIMIENTOS DE PRUEBA
   ============================================================ */

IF NOT EXISTS (SELECT 1 FROM dbo.Pedido)
BEGIN
    EXEC dbo.sp_RegistrarPedido
        @id_cliente = 1,
        @id_plato = 1,
        @cantidad = 2;

    EXEC dbo.sp_RegistrarPedido
        @id_cliente = 2,
        @id_plato = 2,
        @cantidad = 1;
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM dbo.HistorialMovimiento
    WHERE tipo_movimiento = 'INGRESO'
      AND motivo = 'Ingreso inicial de control'
)
BEGIN
    EXEC dbo.sp_RegistrarIngresoStock
        @id_plato = 3,
        @cantidad = 5,
        @motivo = 'Ingreso inicial de control';
END;
GO

/* ============================================================
   8. CONSULTAS DE COMPROBACION
   ============================================================ */

SELECT * FROM dbo.Cliente;
SELECT * FROM dbo.Plato;
SELECT * FROM dbo.Pedido;
SELECT * FROM dbo.HistorialMovimiento;
SELECT * FROM dbo.vw_DetallePedidos;
SELECT * FROM dbo.vw_EstadoInventario;

SELECT dbo.fn_CantidadPedidosCliente(1) AS CantidadPedidosCliente;
SELECT dbo.fn_CantidadMovimientosPlato('Lomo Saltado') AS MovimientosLomoSaltado;

SELECT *
FROM dbo.fn_PlatoPorId(1);

/* JOIN similar a PC03: clientes con sus platos pedidos. */
SELECT
    C.nombre AS cliente,
    P.nombre AS plato,
    PE.cantidad,
    PE.fecha_pedido
FROM dbo.Pedido AS PE
INNER JOIN dbo.Cliente AS C
    ON PE.id_cliente = C.id_cliente
INNER JOIN dbo.Plato AS P
    ON PE.id_plato = P.id_plato
ORDER BY PE.fecha_pedido DESC;

SELECT COUNT(*) AS CantidadClientes
FROM dbo.Cliente;
GO
