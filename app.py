import os

from flask import Flask, render_template, request, redirect, url_for, flash

try:
    import pyodbc as db_driver
    DB_BACKEND = "pyodbc"
except ImportError:
    import mssql_python as db_driver
    DB_BACKEND = "mssql-python"

DB_ERROR = db_driver.Error

app = Flask(__name__)
app.secret_key = "restaurante-clave-segura"

# ------------------------------------------------------------
# CONFIGURACIÓN DE SQL SERVER
# Cambia SERVER si tu instancia tiene otro nombre.
# Ejemplos:
# SERVER = r"localhost"
# SERVER = r"localhost\SQLEXPRESS"
# SERVER = r"DESKTOP-ABC123\SQLEXPRESS"
# ------------------------------------------------------------
SERVER = os.getenv("DB_SERVER", r"localhost")
DATABASE = os.getenv("DB_NAME", "RestauranteAvance1")
DB_USER = os.getenv("DB_USER")
DB_PASSWORD = os.getenv("DB_PASSWORD")
DRIVER = os.getenv("DB_DRIVER", "{ODBC Driver 17 for SQL Server}")


def obtener_conexion():
    """Abre una conexión con SQL Server usando autenticación de Windows."""
    if DB_BACKEND == "pyodbc":
        cadena = (
            f"DRIVER={DRIVER};"
            f"SERVER={SERVER};"
            f"DATABASE={DATABASE};"
            "TrustServerCertificate=yes;"
        )
    else:
        cadena = (
            f"SERVER={SERVER};"
            f"DATABASE={DATABASE};"
            "TrustServerCertificate=yes;"
        )

    if DB_USER and DB_PASSWORD:
        cadena += f"UID={DB_USER};PWD={DB_PASSWORD};"
    else:
        cadena += "Trusted_Connection=yes;"

    return db_driver.connect(cadena)


@app.route("/")
def inicio():
    conexion = None

    try:
        conexion = obtener_conexion()
        cursor = conexion.cursor()

        # La función escalar del proyecto se usa para contar los pedidos.
        cursor.execute("""
            SELECT
                id_cliente,
                nombre,
                telefono,
                dbo.fn_CantidadPedidosCliente(id_cliente) AS cantidad_pedidos
            FROM Cliente
            ORDER BY nombre
        """)
        clientes = cursor.fetchall()

        cursor.execute("""
            SELECT id_plato, nombre, precio, stock_actual
            FROM Plato
            WHERE activo = 1
            ORDER BY nombre
        """)
        platos = cursor.fetchall()

        # La vista reúne la información de Pedido, Cliente y Plato.
        cursor.execute("""
            SELECT TOP 20
                id_pedido,
                cliente,
                plato,
                cantidad,
                precio,
                total,
                fecha_pedido
            FROM dbo.vw_DetallePedidos
            ORDER BY fecha_pedido DESC
        """)
        pedidos = cursor.fetchall()

        cursor.execute("SELECT COUNT(*) FROM Cliente")
        total_clientes = cursor.fetchone()[0]

        cursor.execute("SELECT COUNT(*) FROM Plato")
        total_platos = cursor.fetchone()[0]

        cursor.execute("SELECT COUNT(*) FROM Pedido")
        total_pedidos = cursor.fetchone()[0]

        cursor.execute("""
            SELECT ISNULL(SUM(cantidad * precio), 0)
            FROM dbo.vw_DetallePedidos
            WHERE estado = 'REGISTRADO'
        """)
        total_ventas = cursor.fetchone()[0]

        cursor.execute("""
            SELECT TOP 15
                H.id_movimiento,
                P.nombre AS plato,
                H.tipo_movimiento,
                H.cantidad,
                H.motivo,
                H.fecha_movimiento,
                H.usuario_bd
            FROM dbo.HistorialMovimiento AS H
            INNER JOIN dbo.Plato AS P
                ON H.id_plato = P.id_plato
            ORDER BY H.fecha_movimiento DESC, H.id_movimiento DESC
        """)
        movimientos = cursor.fetchall()

        cursor.execute("SELECT COUNT(*) FROM dbo.HistorialMovimiento")
        total_movimientos = cursor.fetchone()[0]

        return render_template(
            "index.html",
            clientes=clientes,
            platos=platos,
            pedidos=pedidos,
            total_clientes=total_clientes,
            total_platos=total_platos,
            total_pedidos=total_pedidos,
            total_ventas=total_ventas,
            movimientos=movimientos,
            total_movimientos=total_movimientos
        )

    except DB_ERROR as error:
        return (
            "<h2>No se pudo conectar con SQL Server</h2>"
            "<p>Revisa DB_SERVER, DB_NAME, DB_USER y DB_PASSWORD.</p>"
            f"<pre>{error}</pre>"
        ), 500

    finally:
        if conexion is not None:
            conexion.close()


@app.route("/clientes", methods=["POST"])
def registrar_cliente():
    nombre = request.form.get("nombre", "").strip()
    telefono = request.form.get("telefono", "").strip()

    if not nombre:
        flash("El nombre del cliente es obligatorio.", "error")
        return redirect(url_for("inicio"))

    conexion = None

    try:
        conexion = obtener_conexion()
        cursor = conexion.cursor()

        cursor.execute(
            "EXEC dbo.sp_RegistrarCliente ?, ?, ?",
            nombre,
            telefono if telefono else None,
            None
        )

        conexion.commit()
        flash("Cliente registrado correctamente.", "ok")

    except DB_ERROR as error:
        if conexion is not None:
            conexion.rollback()
        flash(f"No se pudo registrar el cliente: {error}", "error")

    finally:
        if conexion is not None:
            conexion.close()

    return redirect(url_for("inicio"))


@app.route("/platos", methods=["POST"])
def registrar_plato():
    nombre = request.form.get("nombre", "").strip()
    precio_texto = request.form.get("precio", "").strip()
    stock_texto = request.form.get("stock", "").strip()

    try:
        precio = float(precio_texto)
        stock = int(stock_texto)

        if not nombre:
            raise ValueError("El nombre es obligatorio.")

        if precio <= 0:
            raise ValueError("El precio debe ser mayor que cero.")

        if stock < 0:
            raise ValueError("El stock no puede ser negativo.")

    except ValueError as error:
        flash(str(error), "error")
        return redirect(url_for("inicio"))

    conexion = None

    try:
        conexion = obtener_conexion()
        cursor = conexion.cursor()

        cursor.execute(
            "EXEC dbo.sp_RegistrarPlato ?, ?, ?, ?",
            nombre,
            "Carta",
            precio,
            stock
        )

        conexion.commit()
        flash("Plato registrado correctamente.", "ok")

    except DB_ERROR as error:
        if conexion is not None:
            conexion.rollback()
        flash(f"No se pudo registrar el plato: {error}", "error")

    finally:
        if conexion is not None:
            conexion.close()

    return redirect(url_for("inicio"))


@app.route("/pedidos", methods=["POST"])
def registrar_pedido():
    try:
        id_cliente = int(request.form.get("id_cliente", "0"))
        id_plato = int(request.form.get("id_plato", "0"))
        cantidad = int(request.form.get("cantidad", "0"))

        if id_cliente <= 0 or id_plato <= 0:
            raise ValueError("Selecciona un cliente y un plato.")

        if cantidad <= 0:
            raise ValueError("La cantidad debe ser mayor que cero.")

    except ValueError as error:
        flash(str(error), "error")
        return redirect(url_for("inicio"))

    conexion = None

    try:
        conexion = obtener_conexion()
        cursor = conexion.cursor()

        # El procedimiento inserta el pedido.
        # Luego el trigger registra la salida y disminuye el stock automáticamente.
        cursor.execute(
            "EXEC dbo.sp_RegistrarPedido ?, ?, ?",
            id_cliente,
            id_plato,
            cantidad
        )

        conexion.commit()
        flash("Pedido registrado y stock actualizado.", "ok")

    except DB_ERROR as error:
        if conexion is not None:
            conexion.rollback()

        mensaje = str(error)

        if "Stock insuficiente" in mensaje:
            flash("No hay stock suficiente para completar el pedido.", "error")
        else:
            flash(f"No se pudo registrar el pedido: {mensaje}", "error")

    finally:
        if conexion is not None:
            conexion.close()

    return redirect(url_for("inicio"))


@app.route("/platos/<int:id_plato>/stock", methods=["POST"])
def aumentar_stock(id_plato):
    try:
        cantidad = int(request.form.get("cantidad_stock", "0"))

        if cantidad <= 0:
            raise ValueError("La cantidad a reponer debe ser mayor que cero.")

    except ValueError as error:
        flash(str(error), "error")
        return redirect(url_for("inicio"))

    conexion = None

    try:
        conexion = obtener_conexion()
        cursor = conexion.cursor()

        cursor.execute(
            "EXEC dbo.sp_RegistrarIngresoStock ?, ?, ?",
            id_plato,
            cantidad,
            "Reposición desde la aplicación web"
        )

        conexion.commit()
        flash("Stock actualizado y movimiento registrado.", "ok")

    except (DB_ERROR, ValueError) as error:
        if conexion is not None:
            conexion.rollback()
        flash(f"No se pudo actualizar el stock: {error}", "error")

    finally:
        if conexion is not None:
            conexion.close()

    return redirect(url_for("inicio"))


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "5000")), debug=True)
